package com.hyzen.pharmd

import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface

/** The flattened copy uses the same normalized coordinates and shaped
 * text as the editor. Editable annotations live in StudioDocumentOps. */
internal object StudioPdfMarks {
    fun paint(canvas: Canvas, marks: List<Map<String, Any?>>, width: Float, height: Float) {
        require(marks.size <= 200) { "Too many annotations on a page." }
        for (mark in marks) {
            val type = mark["tool"] as? String ?: continue
            val raw = mark["points"] as? List<*> ?: continue
            val points = raw.mapNotNull { pair ->
                val values = pair as? List<*> ?: return@mapNotNull null
                if (values.size != 2) return@mapNotNull null
                val x = (values[0] as? Number)?.toFloat() ?: return@mapNotNull null
                val y = (values[1] as? Number)?.toFloat() ?: return@mapNotNull null
                if (!x.isFinite() || !y.isFinite()) return@mapNotNull null
                (x.coerceIn(0f, 1f) * width) to (y.coerceIn(0f, 1f) * height)
            }
            if (points.isEmpty()) continue
            val color = (mark["color"] as? Number)?.toInt() ?: Color.rgb(103, 49, 210)
            val originalWidth = (mark["viewWidth"] as? Number)?.toFloat() ?: width
            val stroke = (((mark["stroke"] as? Number)?.toFloat() ?: 3f) *
                width / maxOf(1f, originalWidth)).coerceIn(.1f, 128f)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = if (type == "highlight") (color and 0x00FFFFFF) or 0x5c000000 else color
                style = Paint.Style.STROKE
                strokeWidth = if (type == "highlight") stroke * 5f else stroke
                strokeCap = Paint.Cap.ROUND
                strokeJoin = Paint.Join.ROUND
            }
            val first = points.first()
            val last = points.last()
            when (type) {
                "line", "ink", "highlight", "underline", "strike", "arrow" -> {
                    val line = Path().apply {
                        moveTo(first.first, first.second)
                        points.drop(1).forEach { lineTo(it.first, it.second) }
                    }
                    canvas.drawPath(line, paint)
                    if(type=="arrow") {
                        val angle=kotlin.math.atan2(last.second-first.second,last.first-first.first)
                        val head=maxOf(10f,stroke*4)
                        canvas.drawLine(last.first,last.second,last.first-head*kotlin.math.cos(angle-.5f),last.second-head*kotlin.math.sin(angle-.5f),paint)
                        canvas.drawLine(last.first,last.second,last.first-head*kotlin.math.cos(angle+.5f),last.second-head*kotlin.math.sin(angle+.5f),paint)
                    }
                }
                "rectangle" -> canvas.drawRect(minOf(first.first, last.first), minOf(first.second, last.second),
                    maxOf(first.first, last.first), maxOf(first.second, last.second), paint)
                "circle" -> canvas.drawOval(RectF(minOf(first.first, last.first), minOf(first.second, last.second),
                    maxOf(first.first, last.first), maxOf(first.second, last.second)), paint)
                "text", "signature", "note" -> {
                    val png = mark["appearance"] as? ByteArray
                    val bounds = mark["labelBounds"] as? List<*>
                    if (png != null && bounds != null) {
                        val r = bounds.map { (it as Number).toFloat() }
                        require(r.size == 4 && r.all { it.isFinite() && it in 0f..1f } &&
                            r[0] < r[2] && r[1] < r[3]) { "Invalid label position." }
                        val picture = BitmapFactory.decodeByteArray(png, 0, png.size)
                            ?: error("Could not read the annotation.")
                        try {
                            val rect = RectF(r[0]*width, r[1]*height, r[2]*width, r[3]*height)
                            canvas.drawBitmap(picture, null, rect, Paint(Paint.FILTER_BITMAP_FLAG))
                        } finally { picture.recycle() }
                    } else {
                        // Older calls may provide just the simple text.
                        val label = mark["text"] as? String ?: ""
                        paint.style = Paint.Style.FILL
                        paint.textSize = (if (type == "signature") 24f else 14f) * width / maxOf(1f, originalWidth)
                        if (type == "signature") paint.typeface = Typeface.create(Typeface.SERIF, Typeface.ITALIC)
                        canvas.drawText(label, first.first, first.second + paint.textSize, paint)
                    }
                }
            }
        }
    }
}
