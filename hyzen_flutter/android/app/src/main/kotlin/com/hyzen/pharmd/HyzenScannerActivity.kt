package com.hyzen.pharmd

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.TypedValue
import android.view.HapticFeedbackConstants
import android.view.View
import android.view.WindowManager
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.camera.core.Camera
import androidx.camera.core.AspectRatio
import androidx.camera.core.FocusMeteringAction
import androidx.camera.view.transform.ImageProxyTransformFactory
import androidx.camera.view.transform.CoordinateTransform
import androidx.camera.view.transform.OutputTransform
import android.view.MotionEvent
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.min

/**
 * Hyzen precision scanner (Q11): live CameraX preview, on-device quadrilateral
 * detection (ScanVision), damped 4-corner overlay, Auto/Manual shutter, flash,
 * page count and a horizontal strip of captured pages. Each capture is
 * perspective-corrected and appended to the durable ScanDraftStore, so pages
 * survive process death. The original photo is kept for later re-cropping.
 */
class HyzenScannerActivity : ComponentActivity() {
    private lateinit var preview: PreviewView
    private lateinit var overlay: QuadOverlay
    private lateinit var status: TextView
    private lateinit var layout: ScannerLayout
    private lateinit var autoBtn: ScannerToggle
    private lateinit var flashBtn: ScannerToggle
    private lateinit var shutter: View
    private lateinit var strip: LinearLayout
    private lateinit var done: TextView
    private val analysisExecutor = Executors.newSingleThreadExecutor()
    private val saveExecutor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var capture: ImageCapture? = null
    private var camera: Camera? = null
    private var auto = true
    private var flash = false
    private var torchPending = false
    private var captureError: String? = null
    private var pageCount = 0
    @Volatile private var busy = false
    private val frameGate = ScannerFrameGate()
    private var lastFingerprint: FloatArray? = null
    private var lastFingerprintAt = 0L
    private var lastDetectAt = -1000L
    private var detectInterval = 110L
    private var lumaBuffer = ByteArray(0)
    @Volatile private var foreground = false
    @Volatile private var analysisEpoch = 0L
    private lateinit var store: ScanDraftStore

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.statusBarColor = Color.BLACK
        window.navigationBarColor = Color.BLACK
        store = ScanDraftStore(this)
        auto = getSharedPreferences("hyzen_scanner", Context.MODE_PRIVATE).getBoolean("auto", true)
        buildUi()
        refreshStrip()
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) startCamera()
        else requestPermissions(arrayOf(Manifest.permission.CAMERA), 41)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 41 && grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) startCamera()
        else { setResult(RESULT_DENIED); finish() }
    }

    private fun dp(v: Float) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, resources.displayMetrics)
    @SuppressLint("SetTextI18n")
    private fun buildUi() {
        preview = PreviewView(this).apply {
            scaleType = PreviewView.ScaleType.FIT_CENTER
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
        }
        preview.setOnTouchListener { _, event ->
            if (event.action == MotionEvent.ACTION_UP) {
                camera?.cameraControl?.startFocusAndMetering(
                    FocusMeteringAction.Builder(preview.meteringPointFactory.createPoint(event.x, event.y)).build()
                )
                preview.performClick()
            }
            true
        }
        overlay = QuadOverlay(this)
        layout = ScannerLayout(this, preview, overlay)
        autoBtn = layout.mode.apply { active = auto; setOnClickListener { toggleAuto() } }
        flashBtn = layout.light.apply { active = flash; setOnClickListener { toggleFlash() } }
        shutter = layout.shutter.apply { setOnClickListener { takePicture(manual = true) } }
        done = layout.done.apply { setOnClickListener { finishWithPages() } }
        layout.close.setOnClickListener { finishWithPages() }
        status = layout.status
        strip = layout.strip
        ViewCompat.setOnApplyWindowInsetsListener(layout) { view, insets ->
            val safe = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            view.setPadding(safe.left, safe.top, safe.right, safe.bottom)
            insets
        }
        setContentView(layout)
        ViewCompat.requestApplyInsets(layout)
        updateControls()
    }

    private fun updateControls() {
        val pages = pageCount
        val canCapture = capture != null && camera != null && !busy && pages < 30
        shutter.isEnabled = canCapture
        shutter.alpha = if (canCapture) 1f else .5f
        autoBtn.isEnabled = !busy
        flashBtn.isEnabled = camera?.cameraInfo?.hasFlashUnit() == true && !busy && !torchPending
        flashBtn.alpha = if (flashBtn.isEnabled) 1f else .5f
        done.isEnabled = pages > 0 && !busy
        done.alpha = if (done.isEnabled) 1f else .6f
    }

    private fun toggleAuto() {
        if (busy) return
        captureError = null
        auto = !auto
        getSharedPreferences("hyzen_scanner", Context.MODE_PRIVATE).edit().putBoolean("auto", auto).apply()
        autoBtn.active = auto
        resetTracking()
    }

    private fun toggleFlash() {
        val currentCamera = camera ?: return
        if (!currentCamera.cameraInfo.hasFlashUnit() || busy || torchPending) return
        val requested = !flash
        val result = currentCamera.cameraControl.enableTorch(requested)
        torchPending = true
        updateControls()
        result.addListener({
            if (isDestroyed || isFinishing) return@addListener
            try {
                result.get()
                flash = requested
                flashBtn.active = flash
            } catch (_: Exception) {
                status.text = "Flash unavailable"
            } finally {
                torchPending = false
                updateControls()
            }
        }, ContextCompat.getMainExecutor(this))
    }

    private fun startCamera() {
        val future = ProcessCameraProvider.getInstance(this)
        future.addListener({
            if (isFinishing || isDestroyed) return@addListener
            try {
                val provider = future.get()
                val previewUse = Preview.Builder().setTargetAspectRatio(AspectRatio.RATIO_4_3).build().also { it.surfaceProvider = preview.surfaceProvider }
                capture = ImageCapture.Builder()
                    .setTargetAspectRatio(AspectRatio.RATIO_4_3)
                    .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                    .setJpegQuality(92)
                    .build()
                val analysis = ImageAnalysis.Builder()
                    .setTargetAspectRatio(AspectRatio.RATIO_4_3)
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .build()
                analysis.setAnalyzer(analysisExecutor) { analyse(it) }
                provider.unbindAll()
                camera = provider.bindToLifecycle(this, CameraSelector.DEFAULT_BACK_CAMERA, previewUse, capture, analysis)
                updateControls()
            } catch (_: Exception) {
                status.text = "Camera unavailable"
                setResult(RESULT_UNAVAILABLE); main.postDelayed({ finish() }, 900)
            }
        }, ContextCompat.getMainExecutor(this))
    }

    override fun onResume() {
        super.onResume()
        foreground = true
        resetTracking()
    }

    override fun onPause() {
        foreground = false
        resetTracking()
        super.onPause()
    }

    private fun resetTracking() {
        analysisEpoch++
        frameGate.resetTracking()
        lastFingerprint = null
        lastFingerprintAt = 0L
        if (::overlay.isInitialized) overlay.setQuad(null, false)
    }

    private fun analyse(image: ImageProxy) {
        val started = SystemClock.elapsedRealtime()
        var ran = false
        try {
            if (!foreground || busy || started - lastDetectAt < detectInterval) return
            val epoch = analysisEpoch
            lastDetectAt = started; ran = true
            val plane = image.planes[0]
            val buf = plane.buffer.duplicate()
            val length = buf.remaining()
            if (lumaBuffer.size != length) lumaBuffer = ByteArray(length)
            buf.get(lumaBuffer, 0, length)
            val rot = image.imageInfo.rotationDegrees
            // Preserve the detector's validated input scale and reuse the
            // camera Y-plane buffer instead of allocating it every frame.
            val gray = ScanVision.grayFromLuma(lumaBuffer, image.width, image.height,
                plane.rowStride, plane.pixelStride, rot, 640)
            val q = ScanVision.detect(gray, refine = false, fast = true)
            val quality = q?.let { ScannerFrameQuality.assess(gray, it.pts) }
            val uprightW = if (rot % 180 == 0) image.width else image.height
            val uprightH = if (rot % 180 == 0) image.height else image.width
            val transform = ImageProxyTransformFactory().apply {
                isUsingRotationDegrees = true
            }.getOutputTransform(image)
            main.post {
                // Never auto-capture from a stale queued frame or from an old
                // camera session after pause, mode switch or shutter press.
                if (epoch == analysisEpoch && foreground && SystemClock.elapsedRealtime() - started <= 500)
                    onDetection(started, q?.pts, quality, uprightW, uprightH, transform)
            }
        } catch (_: Exception) {
            // A malformed frame is a miss; subsequent frames can recover.
        } finally {
            if (ran) detectInterval = (SystemClock.elapsedRealtime() - started + 35).coerceIn(100L, 260L)
            image.close()
        }
    }

    @SuppressLint("SetTextI18n")
    private fun onDetection(at: Long, q: DoubleArray?, quality: ScannerFrameQuality.Reading?,
                            w: Int, h: Int, transform: OutputTransform) {
        if (isFinishing || isDestroyed || busy || captureError != null) return
        if (pageCount >= 30) {
            status.text = "30 page limit · tap Next"
            overlay.setQuad(null, false)
            return
        }
        overlay.setFrame(preview.width, preview.height)
        val target = preview.outputTransform
        if (target == null || preview.width <= 0 || preview.height <= 0) {
            frameGate.resetTracking()
            overlay.setQuad(null, false)
            return
        }
        fun displayQuad(raw: DoubleArray): DoubleArray? {
            val points = FloatArray(8) { (raw[it] * if (it % 2 == 0) w else h).toFloat() }
            try { CoordinateTransform(transform, target).mapPoints(points) } catch (_: Exception) { return null }
            val display = DoubleArray(8) { points[it].toDouble() / if (it % 2 == 0) preview.width else preview.height }
            return display.takeIf { it.all { v -> v.isFinite() && v in 0.0..1.0 } && ScanVision.validQuad(it.toList()) }
        }
        val visible = q?.let { displayQuad(it) }
        if (q != null && visible == null) {
            frameGate.resetTracking()
            overlay.setQuad(null, false)
            status.text = "Fit the whole page in the frame"
            return
        }
        val decision = frameGate.observe(at, q, quality, auto)
        lastFingerprint = quality?.fingerprint?.takeIf { it.isNotEmpty() }
        lastFingerprintAt = at
        overlay.setQuad(decision.quad?.let { displayQuad(it) }, decision.locked)
        val message = when (decision.state) {
            ScannerFrameGate.State.SEARCHING -> "Align the document in the frame"
            ScannerFrameGate.State.FIT_PAGE -> "Fit the whole page in the frame"
            ScannerFrameGate.State.MOVE_CLOSER -> "Move a little closer"
            ScannerFrameGate.State.TOO_DARK -> "More light needed · turn on flash"
            ScannerFrameGate.State.TOO_BLURRY -> "Hold steady · image is blurry"
            ScannerFrameGate.State.DUPLICATE -> "Page already scanned · turn page"
            ScannerFrameGate.State.TRACKING -> if (auto) "Document detected" else "Ready · tap shutter"
            ScannerFrameGate.State.HOLD_STILL -> if (auto) "Hold still…" else "Ready · tap shutter"
            ScannerFrameGate.State.READY -> "Capturing…"
        }
        if (status.text.toString() != message) status.text = message
        if (decision.state == ScannerFrameGate.State.READY) takePicture(manual = false)
    }

    private fun captureFailed(message: String) {
        if (isDestroyed || isFinishing) return
        busy = false
        // Keep the error visible; another explicit shutter tap or mode change is required.
        captureError = message
        resetTracking()
        updateControls()
        status.text = message
    }

    private fun takePicture(manual: Boolean) {
        val cap = capture ?: return
        if (busy || !foreground || isDestroyed || isFinishing || (!manual && captureError != null)) return
        if (store.pages().size >= 30) { status.text = "30 page limit · tap Next"; return }
        captureError = null
        val raw = try {
            File.createTempFile("capture_", ".jpg", cacheDir)
        } catch (_: Exception) {
            captureFailed("Could not create capture – check storage and try again")
            return
        }
        busy = true
        updateControls()
        val fingerprint = lastFingerprint?.takeIf { SystemClock.elapsedRealtime() - lastFingerprintAt <= 500 }?.copyOf()
        resetTracking()
        shutter.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
        overlay.flash()
        status.text = "Saving page…"
        try {
            cap.takePicture(ImageCapture.OutputFileOptions.Builder(raw).build(), saveExecutor, object : ImageCapture.OnImageSavedCallback {
                override fun onImageSaved(output: ImageCapture.OutputFileResults) {
                    try {
                        store.addCaptured(raw.path, null)
                        main.post {
                            if (isDestroyed || isFinishing) return@post
                            busy = false
                            frameGate.markCaptured(fingerprint)
                            refreshStrip()
                            status.text = "Page added · next page"
                        }
                    } catch (_: Throwable) {
                        main.post { captureFailed("Could not save page – check storage and try again") }
                    } finally { raw.delete() }
                }
                override fun onError(exception: ImageCaptureException) {
                    raw.delete()
                    main.post { captureFailed("Capture failed – try again") }
                }
            })
        } catch (_: Exception) {
            raw.delete()
            captureFailed("Capture failed – try again")
        }
    }

    @SuppressLint("SetTextI18n")
    private fun refreshStrip() {
        val pages = store.pages()
        pageCount = pages.size
        layout.pageCount(pageCount)
        updateControls()
        strip.removeAllViews()
        saveExecutor.execute {
            val thumbs = pages.takeLast(12).map { path ->
                try {
                    val o = BitmapFactory.Options().apply { inSampleSize = 8 }
                    BitmapFactory.decodeFile(path, o)
                } catch (_: Throwable) { null }
            }
            main.post {
                if (isDestroyed || isFinishing) {
                    thumbs.forEach { it?.recycle() }
                    return@post
                }
                strip.removeAllViews()
                for (b in thumbs) {
                    val iv = ImageView(this).apply {
                        scaleType = ImageView.ScaleType.CENTER_CROP
                        setImageBitmap(b)
                        background = GradientDrawable().apply { cornerRadius = dp(6f); setStroke(dp(2f).toInt(), Color.WHITE) }
                        clipToOutline = true
                    }
                    strip.addView(iv, LinearLayout.LayoutParams(dp(48f).toInt(), dp(56f).toInt()).apply { marginEnd = dp(8f).toInt() })
                }
            }
        }
    }

    private fun finishWithPages() {
        if (busy) { status.text = "Finishing this page…"; return }
        setResult(Activity.RESULT_OK)
        finish()
    }

    override fun onDestroy() {
        foreground = false
        analysisEpoch++
        super.onDestroy()
        analysisExecutor.shutdown()
        saveExecutor.shutdown()
    }

    /** Draws the damped document outline over the FIT_CENTER preview. */
    class QuadOverlay(ctx: Context) : View(ctx) {
        private var frameW = 0; private var frameH = 0
        private var target: DoubleArray? = null
        private var shown: DoubleArray? = null
        private var locked = false
        private var flashAlpha = 0
        private val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
        private val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeJoin = Paint.Join.ROUND }
        private val dot = Paint(Paint.ANTI_ALIAS_FLAG)
        fun setFrame(w: Int, h: Int) { frameW = w; frameH = h }
        fun setQuad(q: DoubleArray?, lock: Boolean) {
            target = q; locked = lock
            if (q == null) shown = null else if (shown == null) shown = q.copyOf()
            postInvalidateOnAnimation()
        }
        fun flash() { flashAlpha = 170; postInvalidateOnAnimation() }
        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            if (flashAlpha > 0) { canvas.drawColor(Color.argb(flashAlpha, 255, 255, 255)); flashAlpha = max(0, flashAlpha - 28); postInvalidateOnAnimation() }
            val t = target ?: return
            val s = shown ?: return
            var animating = false
            for (i in 0..7) { val d = t[i] - s[i]; if (kotlin.math.abs(d) > 0.0008) animating = true; s[i] += d * 0.45 }
            if (frameW == 0 || frameH == 0) return
            val scale = min(width / frameW.toFloat(), height / frameH.toFloat())
            val ox = (width - frameW * scale) / 2f; val oy = (height - frameH * scale) / 2f
            val p = Path()
            for (i in 0..3) {
                val x = ox + (s[i * 2] * frameW * scale).toFloat(); val y = oy + (s[i * 2 + 1] * frameH * scale).toFloat()
                if (i == 0) p.moveTo(x, y) else p.lineTo(x, y)
            }
            p.close()
            val color = if (locked) TEAL_LIGHT else Color.WHITE
            fill.color = Color.argb(if (locked) 24 else 12, Color.red(TEAL_LIGHT), Color.green(TEAL_LIGHT), Color.blue(TEAL_LIGHT))
            canvas.drawPath(p, fill)
            stroke.color = color; stroke.strokeWidth = resources.displayMetrics.density * 2
            canvas.drawPath(p, stroke)
            dot.color = color
            for (i in 0..3) {
                val x = ox + (s[i * 2] * frameW * scale).toFloat(); val y = oy + (s[i * 2 + 1] * frameH * scale).toFloat()
                canvas.drawCircle(x, y, resources.displayMetrics.density * 4.5f, dot)
                dot.color = Color.WHITE
                canvas.drawCircle(x, y, resources.displayMetrics.density * 2.5f, dot)
                dot.color = color
            }
            if (animating) postInvalidateOnAnimation()
        }
    }

    companion object {
        const val RESULT_DENIED = 2
        const val RESULT_UNAVAILABLE = 3
        val TEAL = 0xFF087F76.toInt()
        val TEAL_LIGHT = 0xFF8BE8B6.toInt()
    }
}

/** Bitmap helpers for perspective correction and filters (Android side). */
object ScanBitmaps {
    fun loadUpright(path: String, maxSide: Int): Bitmap = StudioImages.load(path, maxSide)

    fun warp(src: Bitmap, quad: List<Double>, maxSide: Int): Bitmap {
        if (ScanVision.isFullFrame(quad)) return src.copy(Bitmap.Config.ARGB_8888, false)
        val w = src.width; val h = src.height
        val px = IntArray(w * h); src.getPixels(px, 0, w, 0, 0, w, h)
        val q = DoubleArray(8) { if (it % 2 == 0) quad[it] * w else quad[it] * h }
        val size = ScanVision.targetSize(quad.toDoubleArray(), w, h, maxSide)
        val out = ScanVision.warp(px, w, h, q, size[0], size[1])
        return Bitmap.createBitmap(out, size[0], size[1], Bitmap.Config.ARGB_8888)
    }

    fun enhance(src: Bitmap, filter: String, strength: Int, brightness: Int, contrast: Int): Bitmap {
        val w = src.width; val h = src.height
        val px = IntArray(w * h); src.getPixels(px, 0, w, 0, 0, w, h)
        ScanVision.enhance(px, w, h, filter, strength, brightness, contrast)
        return Bitmap.createBitmap(px, w, h, Bitmap.Config.ARGB_8888)
    }

    fun detect(path: String): List<Double>? {
        val b = StudioImages.load(path, 1400)
        try {
            val px = IntArray(b.width * b.height); b.getPixels(px, 0, b.width, 0, 0, b.width, b.height)
            return ScanVision.detect(ScanVision.grayFromArgb(px, b.width, b.height, 1400))?.toList()
        } finally { b.recycle() }
    }
}
