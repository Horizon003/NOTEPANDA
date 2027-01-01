package com.hyzen.pharmd

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.Typeface
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.min
import kotlin.math.roundToInt

internal val scannerYellow = 0xFFFFDA53.toInt()

/**
 * The camera and its outline share one viewfinder. The controls never cover it, even when Android
 * changes display cutouts or enters split-screen.
 */
internal class ScannerLayout(context: Context, val finder: View) : ViewGroup(context) {
    private val density = resources.displayMetrics.density

    private fun px(dp: Int) = (dp * density).roundToInt()

    private val font = runCatching {
        Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/Outfit-600.ttf")
    }
        .getOrDefault(Typeface.DEFAULT_BOLD)

    val close = ScannerControl(context, ScanControl.CLOSE, font)
    val light = ScannerControl(context, ScanControl.LIGHT, font)
    val mode = ScannerControl(context, ScanControl.MODE, font)
    val shutter = ScannerControl(context, ScanControl.CAPTURE, font)
    val next = ScannerControl(context, ScanControl.NEXT, font)
    val counter = ScannerControl(context, ScanControl.COUNT, font)
    val status =
        TextView(context).apply {
            typeface = font
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_SP, 14f)
            includeFontPadding = false
            maxLines = 2
            importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_YES
            text = "Point at a document"
        }
    val strip = LinearLayout(context).apply { orientation = LinearLayout.HORIZONTAL }
    val thumbnails =
        HorizontalScrollView(context).apply {
            isHorizontalScrollBarEnabled = false
            overScrollMode = OVER_SCROLL_IF_CONTENT_SCROLLS
            addView(strip)
        }
    private val placement = linkedMapOf<View, Rect>()

    init {
        setBackgroundColor(Color.BLACK)
        listOf(finder, close, light, mode, status, thumbnails, counter, shutter, next).forEach {
            addView(it, LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.WRAP_CONTENT))
            placement[it] = Rect()
        }
        light.isEnabled = false
        shutter.isEnabled = false
        pageCount(0)
    }

    fun pageCount(count: Int) {
        counter.pageCount = count
        next.isEnabled = count > 0
        requestLayout()
    }

    private fun place(child: View, x: Int, y: Int, width: Int, height: Int) {
        val w = width.coerceAtLeast(0)
        val h = height.coerceAtLeast(0)
        placement
            .getValue(child)
            .set(x + paddingLeft, y + paddingTop, x + w + paddingLeft, y + h + paddingTop)
        child.measure(
            MeasureSpec.makeMeasureSpec(w, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(h, MeasureSpec.EXACTLY),
        )
    }

    override fun onMeasure(widthSpec: Int, heightSpec: Int) {
        val width = MeasureSpec.getSize(widthSpec)
        val height = MeasureSpec.getSize(heightSpec)
        setMeasuredDimension(width, height)
        val w = (width - paddingLeft - paddingRight).coerceAtLeast(0)
        val h = (height - paddingTop - paddingBottom).coerceAtLeast(0)
        val minTouch = px(48)
        val side = w > h && w >= px(336) && h >= px(168)
        val gap = min(px(10), (if (side) h else w) / 24)
        val button =
            min(px(72), (if (side) h else w) - 2 * minTouch - gap * 4).coerceAtLeast(minTouch)
        val startX: Int
        val startY: Int
        val availableWidth: Int
        val availableHeight: Int
        if (side) {
            val rail = min(px(108), w / 6).coerceAtLeast(minTouch)
            val actionHeight = min(px(64), (h - 4 * gap) / 3).coerceAtLeast(minTouch)
            val capture = min(button, min(rail, h - minTouch * 2 - gap * 4)).coerceAtLeast(minTouch)
            val inset = min(gap, (h - capture - 2 * minTouch).coerceAtLeast(0) / 4)
            val left = gap
            val right = w - rail - gap
            place(close, left + (rail - minTouch) / 2, inset, minTouch, minTouch)
            place(light, left, (h - actionHeight) / 2, rail, actionHeight)
            place(mode, left, h - actionHeight - inset, rail, actionHeight)
            place(counter, right, inset, rail, minTouch)
            place(shutter, right + (rail - capture) / 2, (h - capture) / 2, capture, capture)
            place(next, right, h - minTouch - inset, rail, minTouch)
            startX = rail + 2 * gap
            startY = 0
            availableWidth = w - 2 * startX
            availableHeight = h
        } else {
            val inset = min(gap, (w - 3 * minTouch).coerceAtLeast(0) / 4)
            val action = min(px(116), (w - minTouch - 4 * inset) / 2).coerceAtLeast(minTouch)
            val primary = min(button, (w - 2 * minTouch - 4 * inset)).coerceAtLeast(minTouch)
            val secondary = min(px(116), (w - primary - 4 * inset) / 2).coerceAtLeast(minTouch)
            place(close, inset, gap, minTouch, minTouch)
            place(light, w - 2 * (inset + action), gap, action, minTouch)
            place(mode, w - inset - action, gap, action, minTouch)
            val bottom = h - primary - gap
            val actionY = bottom + (primary - minTouch) / 2
            place(counter, inset, actionY, secondary, minTouch)
            place(shutter, (w - primary) / 2, bottom, primary, primary)
            place(next, w - inset - secondary, actionY, secondary, minTouch)
            startX = 0
            startY = gap + minTouch + gap
            availableWidth = w
            availableHeight = bottom - startY - gap
        }

        // Keep a useful camera area in compact windows. A page count always
        // remains visible, including when there is no room for thumbnails.
        val showStrip = counter.pageCount > 0 && availableHeight >= px(310)
        val stripHeight = if (showStrip) px(62) else 0
        val heightBudget = (availableHeight - stripHeight).coerceAtLeast(0)
        val statusHeight = min(px(68), heightBudget / 3)
        // A changing hint must never resize the preview mid-detection.
        val lineHeight = min(statusHeight, status.lineHeight * 2 + px(6))
        place(status, startX, startY, availableWidth, lineHeight)
        place(finder, startX, startY + lineHeight, availableWidth, heightBudget - lineHeight)
        place(thumbnails, startX, startY + heightBudget, availableWidth, stripHeight)
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        placement.forEach { (child, area) ->
            child.layout(area.left, area.top, area.right, area.bottom)
        }
    }
}

internal enum class ScanControl {
    CLOSE,
    LIGHT,
    MODE,
    CAPTURE,
    NEXT,
    COUNT,
}

/**
 * Icon-only when the complete translated status cannot fit. Semantic names and toggle state are
 * independent of the visible labels.
 */
internal class ScannerControl(
    context: Context,
    private val kind: ScanControl,
    private val font: Typeface,
) : View(context) {
    private val density = resources.displayMetrics.density
    private val ink =
        Paint(Paint.ANTI_ALIAS_FLAG).apply {
            strokeJoin = Paint.Join.ROUND
            strokeCap = Paint.Cap.ROUND
            typeface = font
            textSize =
                android.util.TypedValue.applyDimension(
                    android.util.TypedValue.COMPLEX_UNIT_SP,
                    14f,
                    resources.displayMetrics,
                )
        }
    private val path = Path()
    private val toggle
        get() = kind == ScanControl.LIGHT || kind == ScanControl.MODE

    var pageCount = 0
        set(value) {
            field = value
            contentDescription = "$value of 30 pages"
            invalidate()
        }

    var active = false
        set(value) {
            field = value
            isActivated = value
            invalidate()
        }

    init {
        isClickable = kind != ScanControl.COUNT
        isFocusable = isClickable
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_YES
        contentDescription =
            when (kind) {
                ScanControl.CLOSE -> "Close scanner"
                ScanControl.LIGHT -> "Camera light"
                ScanControl.MODE -> "Automatic capture"
                ScanControl.CAPTURE -> "Capture page"
                ScanControl.NEXT -> "Review pages"
                ScanControl.COUNT -> "0 of 30 pages"
            }
    }

    override fun onInitializeAccessibilityNodeInfo(info: AccessibilityNodeInfo) {
        super.onInitializeAccessibilityNodeInfo(info)
        info.contentDescription = contentDescription
        info.isEnabled = isEnabled
        info.isClickable = isClickable
        info.className =
            when {
                toggle -> "android.widget.Switch"
                isClickable -> "android.widget.Button"
                else -> "android.widget.TextView"
            }
        if (toggle) {
            info.isCheckable = true
            info.isChecked = active
        }
    }

    override fun drawableStateChanged() {
        super.drawableStateChanged()
        invalidate()
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val centerX = width / 2f
        val centerY = height / 2f
        val radius = min(centerX, centerY)
        val primary = active || kind == ScanControl.NEXT
        val foreground = if (primary) 0xff20201e.toInt() else Color.WHITE
        val background =
            when {
                active && kind == ScanControl.LIGHT -> 0xffffe68a.toInt()
                primary -> scannerYellow
                else -> 0xff25252b.toInt()
            }
        ink.style = Paint.Style.FILL
        if (kind == ScanControl.CAPTURE) {
            ink.color = scannerYellow
            ink.alpha = if (isEnabled) 255 else 110
            canvas.drawCircle(centerX, centerY, radius - density * (if (isPressed) 10 else 6), ink)
            ink.style = Paint.Style.STROKE
            ink.strokeWidth = density * 3
            ink.color = if (isFocused) Color.WHITE else scannerYellow
            canvas.drawCircle(centerX, centerY, radius - density * 2, ink)
            return
        }
        if (kind != ScanControl.COUNT) {
            ink.color = background
            ink.alpha =
                when {
                    !isEnabled -> 100
                    isPressed -> 174
                    else -> 255
                }
            canvas.drawRoundRect(0f, 0f, width.toFloat(), height.toFloat(), radius, radius, ink)
        }
        ink.color = foreground
        ink.alpha = if (isEnabled) 255 else 174
        if (isFocused) {
            ink.style = Paint.Style.STROKE
            ink.strokeWidth = 2 * density
            val pad = 3 * density
            canvas.drawRoundRect(
                pad,
                pad,
                width - pad,
                height - pad,
                radius - pad,
                radius - pad,
                ink,
            )
        }
        val label =
            when (kind) {
                ScanControl.LIGHT -> if (active) "On" else "Off"
                ScanControl.MODE -> if (active) "Auto" else "Manual"
                ScanControl.NEXT -> "Next"
                ScanControl.COUNT -> "$pageCount page" + if (pageCount == 1) "" else "s"
                else -> ""
            }
        val space = width - 16 * density
        val labelWidth = ink.measureText(label)
        val metrics = ink.fontMetrics
        val fitsHeight = metrics.descent - metrics.ascent <= height - 4 * density
        val fits = labelWidth + 26 * density <= space && fitsHeight
        val middle = centerY - (metrics.ascent + metrics.descent) / 2f
        val labelOnly = !fits && kind != ScanControl.CLOSE && labelWidth <= space && fitsHeight
        if (kind == ScanControl.COUNT || labelOnly) {
            val text = if (labelOnly || fits) label else pageCount.toString()
            ink.style = Paint.Style.FILL
            canvas.drawText(text, centerX - ink.measureText(text) / 2f, middle, ink)
            return
        }
        val both = fits && label.isNotEmpty()
        if (both) {
            ink.style = Paint.Style.FILL
            val left = centerX - (labelWidth + 26 * density) / 2
            canvas.drawText(
                label,
                if (kind == ScanControl.NEXT) left else left + 26 * density,
                middle,
                ink,
            )
        }
        val shift = if (both) (labelWidth + 6 * density) / 2 else 0f
        canvas.save()
        canvas.translate(centerX + if (kind == ScanControl.NEXT) shift else -shift, centerY)
        canvas.scale(density, density)
        ink.style = Paint.Style.STROKE
        ink.strokeWidth = 1.85f
        path.rewind()
        when (kind) {
            ScanControl.CLOSE -> {
                canvas.drawLine(-6f, -6f, 6f, 6f, ink)
                canvas.drawLine(-6f, 6f, 6f, -6f, ink)
            }
            ScanControl.NEXT -> {
                path.moveTo(-4f, -6f)
                path.lineTo(2f, 0f)
                path.lineTo(-4f, 6f)
            }
            ScanControl.LIGHT -> {
                path.moveTo(1f, -9f)
                path.lineTo(-6f, 1f)
                path.lineTo(0f, 1f)
                path.lineTo(-1f, 9f)
                path.lineTo(6f, -1f)
                path.lineTo(0f, -1f)
                path.close()
                if (active) ink.style = Paint.Style.FILL_AND_STROKE
            }
            ScanControl.MODE -> {
                repeat(4) {
                    canvas.drawLine(-8f, -8f, -4f, -8f, ink)
                    canvas.drawLine(-8f, -8f, -8f, -4f, ink)
                    canvas.rotate(90f)
                }
                if (active) ink.style = Paint.Style.FILL
                canvas.drawCircle(0f, 0f, 3.5f, ink)
            }
        }
        canvas.drawPath(path, ink)
        canvas.restore()
    }
}
