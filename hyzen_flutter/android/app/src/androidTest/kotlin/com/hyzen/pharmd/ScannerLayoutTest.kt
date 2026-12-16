package com.hyzen.pharmd

import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Rect
import android.os.Looper
import android.view.View
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import kotlin.math.roundToInt

@RunWith(AndroidJUnit4::class)
class ScannerLayoutTest {
    private val device get() = InstrumentationRegistry.getInstrumentation()
    private fun withControls(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) return block()
        var failure: Throwable? = null
        device.runOnMainSync { failure = runCatching(block).exceptionOrNull() }
        failure?.let { throw it }
    }

    private fun bounds(view: View): Rect = Rect().also { view.getHitRect(it) }

    @Test fun finderAndTargetsFitInsetsTextScaleAndOrientationChanges() = withControls {
        for (scale in listOf(1f, 2f)) {
            val config = Configuration(device.targetContext.resources.configuration).apply {
                fontScale = scale
            }
            val context = device.targetContext.createConfigurationContext(config)
            fun px(value: Int): Int = (value * context.resources.displayMetrics.density).roundToInt()
            val finder = View(context)
            val root = ScannerLayout(context, finder)
            for ((width,height) in listOf(280 to 540, 390 to 844, 844 to 390, 640 to 280,
                768 to 1024, 1024 to 768, 320 to 480, 224 to 360, 420 to 210)) {
                val horizontal = width > height
                val left = px(if(horizontal) 38 else 0)
                val top = px(if(horizontal) 12 else 32)
                val right = px(if(horizontal) 20 else 0)
                val bottom = px(if(horizontal) 18 else 30)
                val safe = Rect(left,top,px(width)-right,px(height)-bottom)
                root.setPadding(left,top,right,bottom)
                fun measure() {
                    root.measure(View.MeasureSpec.makeMeasureSpec(px(width),View.MeasureSpec.EXACTLY),
                        View.MeasureSpec.makeMeasureSpec(px(height), View.MeasureSpec.EXACTLY))
                    root.layout(0,0,px(width),px(height))
                }
                for(pages in listOf(0,1,30)) {
                    root.pageCount(pages)
                    root.status.text = "Hold still"
                    measure()
                    val initial = bounds(finder)
                    root.status.text = "Turn to the next page"
                    measure()
                    assertEquals(initial, bounds(finder))
                    assertTrue(initial.width()>0 && initial.height()>0)
                    assertTrue(safe.contains(initial))
                    val items = listOf(root.close, root.mode, root.light, root.shutter, root.next, root.counter)
                    val rectangles = items.map(::bounds)
                    for((index,area) in rectangles.withIndex()) {
                        val message = "$width × $height scale $scale target $index $area safe $safe"
                        assertTrue(message,safe.contains(area))
                        assertTrue(message,area.width()>=px(48) && area.height()>=px(48))
                        for(other in rectangles.take(index) + listOf(initial, bounds(root.status), bounds(root.thumbnails))) {
                            if(!other.isEmpty) assertFalse("$message overlaps $other", Rect.intersects(area,other))
                        }
                    }
                    assertEquals(pages>0,root.next.isEnabled)
                    assertTrue(items.all { !it.contentDescription.isNullOrEmpty() })
                }
            }
        }
    }

    @Test fun controlsDrawAndAnnounceToggleState() = withControls {
        val context = device.targetContext
        val layout = ScannerLayout(context, View(context))
        val mode = layout.mode
        val size = (64 * context.resources.displayMetrics.density).roundToInt()
        val exact = View.MeasureSpec.makeMeasureSpec(size,View.MeasureSpec.EXACTLY)
        mode.measure(exact,exact)
        mode.layout(0,0,size,size)
        val images = listOf(false,true).map { active ->
            mode.active = active
            val node = mode.createAccessibilityNodeInfo()
            assertTrue(node.isCheckable)
            assertEquals(active,node.isChecked)
            assertEquals("Automatic capture", node.contentDescription.toString())
            Bitmap.createBitmap(size,size,Bitmap.Config.ARGB_8888).also { mode.draw(Canvas(it)) }
        }
        assertFalse(images.first().sameAs(images.last()))
        images.forEach { it.recycle() }
    }
}
