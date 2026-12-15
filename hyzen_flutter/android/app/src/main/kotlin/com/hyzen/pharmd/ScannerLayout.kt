package com.hyzen.pharmd

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.LayerDrawable
import android.os.Build
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.roundToInt

private val SCANNER_MINT = 0xFFB8F2D3.toInt()
private val SCANNER_INK = 0xFF142D22.toInt()
private val SCANNER_SURFACE = 0xFF292B2F.toInt()
private val SCANNER_BASE = 0xFF131417.toInt()
private val SCANNER_STATUS = 0xFF1D1F23.toInt()

/** A named, checkable control; the visible label is not its accessibility name. */
internal class ScannerToggle(
    context: Context,
    private val accessibleName: String,
    private val onLabel: String,
    private val offLabel: String,
    private val activeColor: Int = SCANNER_MINT,
) : TextView(context) {
    var active: Boolean = false
        set(value) {
            field = value
            updateState()
        }

    init {
        scannerTextStyle()
        isClickable = true
        isFocusable = true
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_YES
        updateState()
    }

    private fun updateState() {
        text = if (active) onLabel else offLabel
        contentDescription = accessibleName
        background = scannerBackground(if (active) activeColor else SCANNER_SURFACE)
        setTextColor(if (active) SCANNER_INK else Color.WHITE)
        if (Build.VERSION.SDK_INT >= 30) stateDescription = if (active) "On" else "Off"
    }

    override fun onInitializeAccessibilityNodeInfo(info: AccessibilityNodeInfo) {
        super.onInitializeAccessibilityNodeInfo(info)
        info.className = "android.widget.Switch"
        info.contentDescription = accessibleName
        info.isCheckable = true
        info.isChecked = active
        if (Build.VERSION.SDK_INT >= 30) info.stateDescription = if (active) "On" else "Off"
    }
}

private fun View.dp(value: Float) = (value * resources.displayMetrics.density).roundToInt()
private fun View.scannerBackground(color: Int) = GradientDrawable().apply {
    cornerRadius = dp(24f).toFloat()
    setColor(color)
}
private fun TextView.scannerTextStyle() {
    setTextColor(Color.WHITE)
    textSize = 13f
    typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
    gravity = Gravity.CENTER
    includeFontPadding = false
    maxLines = 2
    ellipsize = TextUtils.TruncateAt.END
    setPadding(dp(3f), dp(2f), dp(3f), dp(2f))
}

/** Controls never overlay the camera; portrait and landscape use the same state. */
internal class ScannerLayout(context: Context, cameraView: View, overlay: View? = null) : ViewGroup(context) {
    val previewHost = FrameLayout(context).apply {
        background = scannerBackground(Color.BLACK)
        clipToOutline = true
        addView(cameraView, FrameLayout.LayoutParams(-1, -1))
        if (overlay != null) {
            overlay.importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
            addView(overlay, FrameLayout.LayoutParams(-1, -1))
        }
    }
    val close = pill("×", SCANNER_SURFACE).apply { contentDescription = "Close scanner"; textSize = 22f
        background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(SCANNER_SURFACE) } }
    val light = ScannerToggle(context, "Flash", "Flash on", "Flash off", 0xFFFFDA8B.toInt())
    val mode = ScannerToggle(context, "Automatic capture", "Auto", "Manual")
    val status = TextView(context).apply {
        scannerTextStyle()
        text = "Align the document in the frame"
        setTextColor(0xFFB8F2D3.toInt())
        typeface = Typeface.DEFAULT
        textSize = 12f
        accessibilityLiveRegion = ACCESSIBILITY_LIVE_REGION_NONE
    }
    private val statusPanel = LinearLayout(context).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER
        background = scannerBackground(SCANNER_STATUS)
        setPadding(dp(5f), 0, dp(5f), 0)
        addView(TextView(context).apply {
            scannerTextStyle()
            text = "NotePanda Scan"
            textSize = 15f
            maxLines = 1
        }, LinearLayout.LayoutParams(-1, 0, 1f))
        addView(status, LinearLayout.LayoutParams(-1, 0, 1.2f))
    }
    val counter = pill("0 pages", SCANNER_SURFACE)
    val shutter = View(context).apply {
        val ring = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(SCANNER_BASE)
            setStroke(dp(2f), SCANNER_MINT)
        }
        val disk = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.WHITE) }
        background = LayerDrawable(arrayOf(ring, disk)).apply {
            setLayerInset(1, dp(6f), dp(6f), dp(6f), dp(6f))
        }
        contentDescription = "Capture page"
        isFocusable = true
        isClickable = true
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_YES
    }
    val done = pill("Next", SCANNER_MINT).apply { setTextColor(SCANNER_INK) }
    val strip = LinearLayout(context).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        setPadding(dp(4f), 0, dp(4f), 0)
    }
    val thumbnailScroll = HorizontalScrollView(context).apply {
        isHorizontalScrollBarEnabled = false
        addView(strip, FrameLayout.LayoutParams(-2, -1))
        visibility = GONE
    }
    private var count = 0
    private var bounds: Map<ScannerSlot, ScannerRect> = emptyMap()
    internal val slots = linkedMapOf<ScannerSlot, View>(
        ScannerSlot.PREVIEW to previewHost, ScannerSlot.CLOSE to close,
        ScannerSlot.LIGHT to light, ScannerSlot.MODE to mode, ScannerSlot.STATUS to statusPanel,
        ScannerSlot.STRIP to thumbnailScroll, ScannerSlot.COUNTER to counter,
        ScannerSlot.SHUTTER to shutter, ScannerSlot.DONE to done,
    )

    init {
        setBackgroundColor(SCANNER_BASE)
        slots.values.forEach { addView(it) }
        pageCount(0)
    }

    private fun pill(label: String, color: Int) = TextView(context).apply {
        text = label
        scannerTextStyle()
        background = scannerBackground(color)
    }

    fun pageCount(pages: Int) {
        count = pages.coerceIn(0, 30)
        counter.text = "$count page${if (count == 1) "" else "s"}"
        counter.contentDescription = "$count scanned page${if (count == 1) "" else "s"}"
        thumbnailScroll.visibility = if (count > 0) VISIBLE else GONE
        requestLayout()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val w = resolveSize(dp(390f), widthMeasureSpec)
        val h = resolveSize(dp(844f), heightMeasureSpec)
        setMeasuredDimension(w, h)
        bounds = ScannerLayoutGeometry.calculate(
            w - paddingLeft - paddingRight, h - paddingTop - paddingBottom,
            resources.displayMetrics.density, resources.configuration.fontScale, count,
        )
        slots.forEach { (slot, view) ->
            val r = bounds.getValue(slot)
            view.measure(MeasureSpec.makeMeasureSpec(r.w, MeasureSpec.EXACTLY), MeasureSpec.makeMeasureSpec(r.h, MeasureSpec.EXACTLY))
        }
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        slots.forEach { (slot, view) ->
            val r = bounds.getValue(slot)
            view.layout(paddingLeft + r.x, paddingTop + r.y, paddingLeft + r.right, paddingTop + r.bottom)
        }
    }
}
