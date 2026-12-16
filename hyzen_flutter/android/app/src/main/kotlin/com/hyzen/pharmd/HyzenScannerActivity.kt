package com.hyzen.pharmd

import android.Manifest
import android.animation.ValueAnimator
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
import android.graphics.drawable.GradientDrawable
import android.hardware.display.DisplayManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.Surface
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.camera.view.transform.CoordinateTransform
import androidx.camera.view.transform.ImageProxyTransformFactory
import androidx.camera.view.transform.OutputTransform
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.max
import kotlin.math.min

/**
 * Hyzen precision scanner (Q11): live CameraX preview, on-device quadrilateral detection
 * (ScanVision), damped 4-corner overlay, Auto/Manual shutter, flash, page count and a horizontal
 * strip of captured pages. Each capture is perspective-corrected and appended to the durable
 * ScanDraftStore, so pages survive process death. The original photo is kept for later re-cropping.
 */
class HyzenScannerActivity : ComponentActivity() {
    private lateinit var preview: PreviewView
    private lateinit var overlay: QuadOverlay
    private lateinit var controls: ScannerLayout
    private val status
        get() = controls.status

    private val shutter
        get() = controls.shutter

    private val strip
        get() = controls.strip

    private var analysis: ImageAnalysis? = null
    private var viewfinder: Preview? = null
    private var rotation = Surface.ROTATION_0
    @Volatile private var frameVersion = 0
    private val displayListener =
        object : DisplayManager.DisplayListener {
            override fun onDisplayAdded(id: Int) = Unit

            override fun onDisplayRemoved(id: Int) = Unit

            override fun onDisplayChanged(id: Int) {
                if (id == preview.display?.displayId) syncRotation()
            }
        }
    private val analysisExecutor = Executors.newSingleThreadExecutor()
    private val saveExecutor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var capture: ImageCapture? = null
    private var camera: Camera? = null
    private var auto = true
    private var flash = false
    @Volatile private var busy = false
    private var awaitingNextPage = false
    private var capturedQuad: DoubleArray? = null
    private var missingFrames = 0
    private var stableSince = 0L
    private var lastQuad: DoubleArray? = null
    private var lastDetectAt = 0L
    private var analysing = false
    private var hintUntil = 0L
    private var active = false
    private var stripVersion = 0
    private lateinit var store: ScanDraftStore
    private val requestCamera = registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) startCamera()
        else {
            setResult(RESULT_DENIED)
            finish()
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        WindowCompat.getInsetsController(window, window.decorView).apply {
            isAppearanceLightStatusBars = false
            isAppearanceLightNavigationBars = false
        }
        store = ScanDraftStore(this)
        auto = getSharedPreferences("hyzen_scanner", Context.MODE_PRIVATE).getBoolean("auto", true)
        buildUi()
        refreshStrip()
        onBackPressedDispatcher.addCallback(
            this,
            object : OnBackPressedCallback(true) {
                override fun handleOnBackPressed() = finishWithPages()
            },
        )
        if (
            ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) ==
                PackageManager.PERMISSION_GRANTED
        )
            startCamera()
        else requestCamera.launch(Manifest.permission.CAMERA)
    }

    private fun dp(v: Float) =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, resources.displayMetrics)

    override fun onStart() {
        super.onStart()
        active = true
        getSystemService(DisplayManager::class.java)?.registerDisplayListener(displayListener, main)
        preview.post { syncRotation() }
        controls.light.isEnabled = camera?.cameraInfo?.hasFlashUnit() == true
    }

    override fun onStop() {
        active = false
        getSystemService(DisplayManager::class.java)?.unregisterDisplayListener(displayListener)
        // CameraX releases the torch when the activity stops.
        flash = false
        controls.light.active = false
        resetDetection()
        super.onStop()
    }

    private fun resetDetection() {
        frameVersion++
        stableSince = 0L
        lastQuad = null
        capturedQuad = null
        missingFrames = 0
        overlay.setQuad(null, false)
    }

    private fun syncRotation() {
        val next = preview.display?.rotation ?: return
        if (rotation == next) return
        rotation = next
        resetDetection()
        analysis?.targetRotation = next
        capture?.targetRotation = next
        viewfinder?.targetRotation = next
    }

    @SuppressLint("SetTextI18n")
    private fun buildUi() {
        val root = FrameLayout(this)
        preview =
            PreviewView(this).apply {
                scaleType = PreviewView.ScaleType.FIT_CENTER
                implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            }
        preview.setOnTouchListener { _, event ->
            if (event.action == MotionEvent.ACTION_UP) {
                camera
                    ?.cameraControl
                    ?.startFocusAndMetering(
                        FocusMeteringAction.Builder(
                                preview.meteringPointFactory.createPoint(event.x, event.y)
                            )
                            .build()
                    )
                preview.performClick()
            }
            true
        }
        root.addView(preview, FrameLayout.LayoutParams(-1, -1))
        overlay = QuadOverlay(this)
        root.addView(overlay, FrameLayout.LayoutParams(-1, -1))

        controls = ScannerLayout(this, root)
        controls.mode.active = auto
        controls.close.setOnClickListener { finishWithPages() }
        controls.mode.setOnClickListener { toggleAuto() }
        controls.light.setOnClickListener { toggleFlash() }
        controls.next.setOnClickListener { finishWithPages() }
        shutter.setOnClickListener { takePicture() }
        ViewCompat.setOnApplyWindowInsetsListener(controls) { view, insets ->
            val bars =
                insets.getInsets(
                    WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout()
                )
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            insets
        }
        setContentView(controls)
        ViewCompat.requestApplyInsets(controls)
    }

    private fun toggleAuto() {
        auto = !auto
        getSharedPreferences("hyzen_scanner", Context.MODE_PRIVATE)
            .edit()
            .putBoolean("auto", auto)
            .apply()
        controls.mode.active = auto
        stableSince = android.os.SystemClock.elapsedRealtime()
        awaitingNextPage = false
        hint(if (auto) "Automatic capture" else "Tap to capture")
    }

    private fun hint(label: String) {
        overlay.setQuad(null,false)
        lastQuad = null
        status.text = label
        hintUntil = android.os.SystemClock.elapsedRealtime() + 1500L
    }

    private fun toggleFlash() {
        val current = camera ?: return
        if (!current.cameraInfo.hasFlashUnit()) return
        val requested = !flash
        controls.light.isEnabled = false
        val operation = current.cameraControl.enableTorch(requested)
        operation.addListener(
            {
                if (active && !isDestroyed && !isFinishing) {
                    controls.light.isEnabled = true
                    try {
                        operation.get()
                        flash = requested
                        controls.light.active = requested
                    } catch (_: Exception) {
                        hint("Light unavailable")
                    }
                }
            },
            ContextCompat.getMainExecutor(this),
        )
    }

    private fun startCamera() {
        val future = ProcessCameraProvider.getInstance(this)
        future.addListener(
            {
                if (isFinishing || isDestroyed) return@addListener
                try {
                    syncRotation()
                    val provider = future.get()
                    val selector = ResolutionSelector.Builder()
                        .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                        .build()
                    val previewUse =
                        Preview.Builder()
                            .setTargetRotation(rotation)
                            .setResolutionSelector(selector)
                            .build()
                            .also { it.surfaceProvider = preview.surfaceProvider }
                    viewfinder = previewUse
                    capture =
                        ImageCapture.Builder()
                            .setTargetRotation(rotation)
                            .setResolutionSelector(selector)
                            .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                            .setJpegQuality(92)
                            .build()
                    val analyser =
                        ImageAnalysis.Builder()
                            .setTargetRotation(rotation)
                            .setResolutionSelector(selector)
                            .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                            .build()
                    analysis = analyser
                    analyser.setAnalyzer(analysisExecutor) { analyse(it) }
                    provider.unbindAll()
                    camera =
                        provider.bindToLifecycle(
                            this,
                            CameraSelector.DEFAULT_BACK_CAMERA,
                            previewUse,
                            capture,
                            analyser,
                        )
                    controls.light.isEnabled = camera?.cameraInfo?.hasFlashUnit() == true
                    shutter.isEnabled = true
                } catch (_: Exception) {
                    status.text = "Camera unavailable"
                    setResult(RESULT_UNAVAILABLE)
                    main.postDelayed({ finish() }, 900)
                }
            },
            ContextCompat.getMainExecutor(this),
        )
    }

    private fun analyse(image: ImageProxy) {
        try {
            val now = android.os.SystemClock.elapsedRealtime()
            if (busy || analysing || now - lastDetectAt < 110) return
            analysing = true
            lastDetectAt = now
            val version = frameVersion
            val plane = image.planes[0]
            val buf = plane.buffer
            val bytes = ByteArray(buf.remaining())
            buf.get(bytes)
            val rot = image.imageInfo.rotationDegrees
            val gray =
                ScanVision.grayFromLuma(
                    bytes,
                    image.width,
                    image.height,
                    plane.rowStride,
                    plane.pixelStride,
                    rot,
                    640,
                )
            val q = ScanVision.detect(gray, refine = false, fast = true)
            val uprightW = if (rot % 180 == 0) image.width else image.height
            val uprightH = if (rot % 180 == 0) image.height else image.width
            val transform =
                ImageProxyTransformFactory()
                    .apply {
                        isUsingRotationDegrees = true
                    }
                    .getOutputTransform(image)
            main.post {
                // Ignore a queued frame from the previous display rotation.
                if (
                    version == frameVersion &&
                        camera?.cameraInfo?.getSensorRotationDegrees(rotation) == rot
                ) {
                    onDetection(q?.pts, uprightW, uprightH, transform)
                }
            }
        } catch (_: Throwable) {} finally {
            analysing = false
            image.close()
        }
    }

    @SuppressLint("SetTextI18n")
    private fun onDetection(q: DoubleArray?, w: Int, h: Int, transform: OutputTransform) {
        if (!active || isFinishing || isDestroyed || busy) return
        overlay.setFrame(preview.width, preview.height)
        val now = android.os.SystemClock.elapsedRealtime()
        if (now < hintUntil) return
        if (q == null) {
            missingFrames++
            if (missingFrames < 3) return
            awaitingNextPage = false
            overlay.setQuad(null, false)
            lastQuad = null
            stableSince = 0
            status.text = "Looking for edges…"
            return
        }
        missingFrames = 0
        if (awaitingNextPage) {
            if (capturedQuad == null) capturedQuad = q.copyOf()
            if (capturedQuad?.let { ScanVision.cornerDistance(it, q) > .07 } == true) {
                awaitingNextPage = false
                stableSince = now
            } else {
                status.text = "Turn to the next page"
                return
            }
        }
        val prev = lastQuad
        val moved = prev == null || ScanVision.cornerDistance(prev, q) > 0.025
        if (moved) stableSince = now
        lastQuad = q
        val stable = now - stableSince
        val ready = auto && stable > 900
        val target = preview.outputTransform
        if (target != null && preview.width > 0 && preview.height > 0) {
            val points = FloatArray(8) { (q[it] * if (it % 2 == 0) w else h).toFloat() }
            CoordinateTransform(transform, target).mapPoints(points)
            val display =
                DoubleArray(8) {
                    points[it].toDouble() / if (it % 2 == 0) preview.width else preview.height
                }
            overlay.setQuad(display, !moved && stable > 400)
        }
        status.text =
            when {
                !auto -> "Tap to capture"
                ready -> "Capturing…"
                stable > 400 -> "Hold still…"
                else -> "Document found"
            }
        if (ready) takePicture()
    }

    private fun takePicture() {
        val cap = capture ?: return
        if (busy || !active) return
        if (store.pages().size >= 30) {
            hint("30 pages · tap Next")
            return
        }
        val raw =
            try {
                File.createTempFile("capture_", ".jpg", cacheDir)
            } catch (_: Exception) {
                hint("Check available storage")
                return
            }
        busy = true
        shutter.isEnabled = false
        controls.next.isEnabled = false
        val version = frameVersion
        val quad = lastQuad?.copyOf()
        shutter.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
        overlay.flash()
        status.text = "Saving page…"

        fun complete(error: String?) {
            raw.delete()
            main.post {
                if (isDestroyed || isFinishing) return@post
                busy = false
                shutter.isEnabled = true
                stableSince = android.os.SystemClock.elapsedRealtime()
                if (error == null) {
                    capturedQuad = quad?.takeIf { version == frameVersion }
                    awaitingNextPage = auto
                    refreshStrip()
                } else {
                    controls.next.isEnabled = store.pages().isNotEmpty()
                }
                hint(error ?: "Page added")
            }
        }
        try {
            cap.takePicture(
                ImageCapture.OutputFileOptions.Builder(raw).build(),
                saveExecutor,
                object : ImageCapture.OnImageSavedCallback {
                    override fun onImageSaved(output: ImageCapture.OutputFileResults) {
                        val result = runCatching { store.addCaptured(raw.path, quad?.toList()) }
                        complete(if (result.isSuccess) null else "Could not save page")
                    }

                    override fun onError(exception: ImageCaptureException) =
                        complete("Capture failed")
                },
            )
        } catch (_: Exception) {
            complete("Capture failed")
        }
    }

    @SuppressLint("SetTextI18n")
    private fun refreshStrip() {
        val pages = store.pages()
        val generation = ++stripVersion
        controls.pageCount(pages.size)
        strip.removeAllViews()
        saveExecutor.execute {
            val thumbs =
                pages.takeLast(12).map { path ->
                    try {
                        val o = BitmapFactory.Options().apply { inSampleSize = 8 }
                        BitmapFactory.decodeFile(path, o)
                    } catch (_: Throwable) {
                        null
                    }
                }
            main.post {
                if (generation != stripVersion || isDestroyed || isFinishing) return@post
                strip.removeAllViews()
                for ((index, b) in thumbs.withIndex()) {
                    val iv =
                        ImageView(this).apply {
                            scaleType = ImageView.ScaleType.CENTER_CROP
                            contentDescription = "Page " + (pages.size - thumbs.size + index + 1)
                            setImageBitmap(b)
                            background =
                                GradientDrawable().apply {
                                    cornerRadius = dp(6f)
                                    setStroke(dp(2f).toInt(), Color.WHITE)
                                }
                            clipToOutline = true
                        }
                    strip.addView(
                        iv,
                        LinearLayout.LayoutParams(dp(44f).toInt(), dp(58f).toInt()).apply {
                            rightMargin = dp(8f).toInt()
                        },
                    )
                }
                controls.thumbnails.post { controls.thumbnails.fullScroll(View.FOCUS_RIGHT) }
            }
        }
    }

    private fun finishWithPages() {
        if (busy) {
            status.text = "Finishing this page…"
            return
        }
        setResult(Activity.RESULT_OK)
        finish()
    }

    override fun onDestroy() {
        main.removeCallbacksAndMessages(null)
        analysis?.clearAnalyzer()
        super.onDestroy()
        analysisExecutor.shutdown()
        saveExecutor.shutdown()
    }

    /** Draws the damped document outline over the FIT_CENTER preview. */
    class QuadOverlay(ctx: Context) : View(ctx) {
        private var frameW = 0
        private var frameH = 0
        private var target: DoubleArray? = null
        private var shown: DoubleArray? = null
        private var locked = false
        private var flashAlpha = 0
        private val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
        private val stroke =
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeJoin = Paint.Join.ROUND
            }
        private val dot = Paint(Paint.ANTI_ALIAS_FLAG)

        fun setFrame(w: Int, h: Int) {
            frameW = w
            frameH = h
        }

        fun setQuad(q: DoubleArray?, lock: Boolean) {
            target = q
            locked = lock
            if (q == null) shown = null
            else if (shown == null || !motionEnabled()) shown = q.copyOf()
            postInvalidateOnAnimation()
        }

        private fun motionEnabled() =
            if (android.os.Build.VERSION.SDK_INT >= 26) {
                ValueAnimator.areAnimatorsEnabled()
            } else {
                android.provider.Settings.Global.getFloat(
                    context.contentResolver,
                    android.provider.Settings.Global.ANIMATOR_DURATION_SCALE,
                    1f,
                ) > 0
            }

        fun flash() {
            if (motionEnabled()) {
                flashAlpha = 120
                postInvalidateOnAnimation()
            }
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            if (flashAlpha > 0) {
                canvas.drawColor(Color.argb(flashAlpha, 255, 255, 255))
                flashAlpha = max(0, flashAlpha - 28)
                postInvalidateOnAnimation()
            }
            val t = target ?: return
            val s = shown ?: return
            var animating = false
            for (i in 0..7) {
                val d = t[i] - s[i]
                if (kotlin.math.abs(d) > 0.0008) animating = true
                s[i] += d * 0.45
            }
            if (frameW == 0 || frameH == 0) return
            val scale = min(width / frameW.toFloat(), height / frameH.toFloat())
            val ox = (width - frameW * scale) / 2f
            val oy = (height - frameH * scale) / 2f
            val p = Path()
            for (i in 0..3) {
                val x = ox + (s[i * 2] * frameW * scale).toFloat()
                val y = oy + (s[i * 2 + 1] * frameH * scale).toFloat()
                if (i == 0) p.moveTo(x, y) else p.lineTo(x, y)
            }
            p.close()
            val color = if (locked) TEAL_LIGHT else Color.WHITE
            fill.color =
                Color.argb(
                    if (locked) 70 else 40,
                    Color.red(TEAL),
                    Color.green(TEAL),
                    Color.blue(TEAL),
                )
            canvas.drawPath(p, fill)
            stroke.color = color
            stroke.strokeWidth = resources.displayMetrics.density * 3
            canvas.drawPath(p, stroke)
            dot.color = color
            for (i in 0..3) {
                val x = ox + (s[i * 2] * frameW * scale).toFloat()
                val y = oy + (s[i * 2 + 1] * frameH * scale).toFloat()
                canvas.drawCircle(x, y, resources.displayMetrics.density * 7, dot)
            }
            if (animating) postInvalidateOnAnimation()
        }
    }

    companion object {
        const val RESULT_DENIED = 2
        const val RESULT_UNAVAILABLE = 3
        val TEAL = 0xFF087F76.toInt()
        val TEAL_LIGHT = 0xFF5FD1C1.toInt()
    }
}

/** Bitmap helpers for perspective correction and filters (Android side). */
object ScanBitmaps {
    fun loadUpright(path: String, maxSide: Int): Bitmap = StudioImages.load(path, maxSide)

    fun warp(src: Bitmap, quad: List<Double>, maxSide: Int): Bitmap {
        if (ScanVision.isFullFrame(quad)) return src.copy(Bitmap.Config.ARGB_8888, false)
        val w = src.width
        val h = src.height
        val px = IntArray(w * h)
        src.getPixels(px, 0, w, 0, 0, w, h)
        val q = DoubleArray(8) { if (it % 2 == 0) quad[it] * w else quad[it] * h }
        val size = ScanVision.targetSize(quad.toDoubleArray(), w, h, maxSide)
        val out = ScanVision.warp(px, w, h, q, size[0], size[1])
        return Bitmap.createBitmap(out, size[0], size[1], Bitmap.Config.ARGB_8888)
    }

    fun enhance(
        src: Bitmap,
        filter: String,
        strength: Int,
        brightness: Int,
        contrast: Int,
    ): Bitmap {
        val w = src.width
        val h = src.height
        val px = IntArray(w * h)
        src.getPixels(px, 0, w, 0, 0, w, h)
        ScanVision.enhance(px, w, h, filter, strength, brightness, contrast)
        return Bitmap.createBitmap(px, w, h, Bitmap.Config.ARGB_8888)
    }

    fun detect(path: String): List<Double>? {
        val b = StudioImages.load(path, 1400)
        try {
            val px = IntArray(b.width * b.height)
            b.getPixels(px, 0, b.width, 0, 0, b.width, b.height)
            return ScanVision.detect(ScanVision.grayFromArgb(px, b.width, b.height, 1400))?.toList()
        } finally {
            b.recycle()
        }
    }
}
