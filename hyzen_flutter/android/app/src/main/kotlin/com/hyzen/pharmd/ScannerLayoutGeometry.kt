package com.hyzen.pharmd

import kotlin.math.roundToInt

/** Pixel rectangles shared by the native scanner and the host-side layout tests. */
internal data class ScannerRect(val x: Int, val y: Int, val w: Int, val h: Int) {
    val right get() = x + w
    val bottom get() = y + h
    fun overlaps(other: ScannerRect) = w > 0 && h > 0 && other.w > 0 && other.h > 0 &&
        x < other.right && right > other.x && y < other.bottom && bottom > other.y
}

internal enum class ScannerSlot { PREVIEW, CLOSE, LIGHT, MODE, STATUS, STRIP, COUNTER, SHUTTER, DONE }

internal object ScannerLayoutGeometry {
    /** Available bounds exclude system bars and display cutouts. */
    fun calculate(width: Int, height: Int, density: Float, fontScale: Float, pages: Int): Map<ScannerSlot, ScannerRect> {
        fun dp(value: Float) = (value * density).roundToInt().coerceAtLeast(1)
        val w = width.coerceAtLeast(0)
        val h = height.coerceAtLeast(0)
        val g = dp(6f)
        val inset = dp(8f)
        val target = dp(48f)
        val row = dp(if (fontScale > 1.3f) 64f else 56f)
        val statusH = dp(if (fontScale > 1.3f) 88f else 58f)
        val stripH = if (pages > 0) dp(64f) else 0
        val rects = linkedMapOf<ScannerSlot, ScannerRect>()
        fun put(slot: ScannerSlot, x: Int, y: Int, right: Int, bottom: Int) {
            val left = x.coerceIn(0, w)
            val top = y.coerceIn(0, h)
            rects[slot] = ScannerRect(left, top, right.coerceIn(left, w) - left, bottom.coerceIn(top, h) - top)
        }
        fun centerShutter(x: Int, y: Int, width: Int, height: Int) {
            val size = minOf(dp(72f), width, height).coerceAtLeast(0)
            val left = x + (width - size) / 2
            val top = y + (height - size) / 2
            put(ScannerSlot.SHUTTER, left, top, left + size, top + size)
        }
        fun columns(slots: List<ScannerSlot>, x: Int, y: Int, width: Int, height: Int) {
            val usable = (width - g * (slots.size - 1)).coerceAtLeast(0)
            slots.forEachIndexed { i, slot ->
                val l = x + usable * i / slots.size + g * i
                val r = x + usable * (i + 1) / slots.size + g * i
                if (slot == ScannerSlot.SHUTTER) centerShutter(l, y, r - l, height)
                else put(slot, l, y, r, y + height)
            }
        }
        val landscape = w > h && w >= dp(420f) && h >= target * 4 + g * 3 + inset * 2
        if (landscape) {
            val railW = (w * .40f).roundToInt().coerceIn(dp(164f), dp(240f))
            val railX = w - inset - railW
            val leftEnd = railX - g
            val rh = minOf(row, (h - inset * 2 - g * 3) / 4)
            var y = inset
            put(ScannerSlot.CLOSE, railX, y, railX + rh, y + rh)
            put(ScannerSlot.LIGHT, railX + rh + g, y, w - inset, y + rh)
            y += rh + g
            put(ScannerSlot.MODE, railX, y, w - inset, y + rh)
            y += rh + g
            centerShutter(railX, y, railW, rh)
            y += rh + g
            columns(listOf(ScannerSlot.COUNTER, ScannerSlot.DONE), railX, y, railW, rh)
            val statusBottom = inset + statusH
            val previewBottom = h - inset - if (stripH > 0) stripH + g else 0
            put(ScannerSlot.STATUS, inset, inset, leftEnd, statusBottom)
            put(ScannerSlot.PREVIEW, inset, statusBottom + g, leftEnd, previewBottom)
            put(ScannerSlot.STRIP, inset, previewBottom + g, leftEnd, if (stripH > 0) h - inset else previewBottom + g)
        } else {
            val innerW = (w - inset * 2).coerceAtLeast(0)
            val topH = row
            val bottomH = maxOf(row, dp(72f))
            val statusTop = inset + topH + g
            val statusBottom = statusTop + statusH
            val bottomTop = h - inset - bottomH
            val previewBottom = bottomTop - g - if (stripH > 0) stripH + g else 0
            val closeW = topH.coerceAtMost((innerW - target * 2 - g * 2).coerceAtLeast(0))
            put(ScannerSlot.CLOSE, inset, inset, inset + closeW, inset + topH)
            columns(listOf(ScannerSlot.LIGHT, ScannerSlot.MODE), inset + closeW + g, inset, innerW - closeW - g, topH)
            put(ScannerSlot.STATUS, inset, statusTop, w - inset, statusBottom)
            put(ScannerSlot.PREVIEW, inset, statusBottom + g, w - inset, previewBottom)
            put(ScannerSlot.STRIP, inset, previewBottom + g, w - inset, if (stripH > 0) bottomTop - g else previewBottom + g)
            columns(listOf(ScannerSlot.COUNTER, ScannerSlot.SHUTTER, ScannerSlot.DONE), inset, bottomTop, innerW, bottomH)
        }
        return rects
    }
}
