package com.hyzen.pharmd

import android.content.res.Configuration
import android.graphics.Rect
import android.view.View
import android.widget.ImageView
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ScannerLayoutTest {
    @Test fun controlsRemainSeparateFromPreviewAndHaveTouchTargets() {
        val instrument = InstrumentationRegistry.getInstrumentation()
        instrument.runOnMainSync {
            val sizes = listOf(280 to 530, 320 to 550, 360 to 640, 390 to 844, 412 to 915,
                640 to 280, 844 to 390, 1024 to 768, 768 to 1024)
            val controls = listOf(ScannerSlot.CLOSE, ScannerSlot.LIGHT, ScannerSlot.MODE, ScannerSlot.SHUTTER, ScannerSlot.DONE)
            for ((width, height) in sizes) for (scale in listOf(1f, 2f)) for (pages in listOf(0, 1, 30)) {
                val config = Configuration(instrument.targetContext.resources.configuration).apply {
                    fontScale = scale
                    densityDpi = 160
                }
                val context = instrument.targetContext.createConfigurationContext(config)
                val root = ScannerLayout(context, ImageView(context))
                root.setPadding(if (width > height) 34 else 0, if (width > height) 12 else 28, 0, 20)
                root.pageCount(pages)
                root.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY))
                root.layout(0, 0, width, height)
                val name = "${width}x$height scale=$scale pages=$pages"
                val visible = root.slots.filterValues { it.visibility == View.VISIBLE }
                for (slot in controls) {
                    val v = visible.getValue(slot)
                    assertTrue("$name $slot", v.width >= 48 && v.height >= 48)
                }
                for ((slot, view) in visible) {
                    val r = Rect(view.left, view.top, view.right, view.bottom)
                    assertTrue("$name $slot bounds", r.left >= 0 && r.top >= 0 && r.right <= width && r.bottom <= height)
                    for ((other, v) in visible) if (other != slot) {
                        assertFalse("$name $slot overlaps $other", Rect.intersects(r, Rect(v.left, v.top, v.right, v.bottom)))
                    }
                }
                assertEquals(pages > 0, root.thumbnailScroll.visibility == View.VISIBLE)
            }
        }
    }

    @Test fun automaticCaptureAndFlashHaveStableNamesAndCheckedState() {
        val instrument = InstrumentationRegistry.getInstrumentation()
        instrument.runOnMainSync {
            val context = instrument.targetContext
            val root = ScannerLayout(context, ImageView(context))
            for ((control, name) in listOf(root.mode to "Automatic capture", root.light to "Flash")) {
                for (active in listOf(false, true, false)) {
                    control.active = active
                    val info = control.createAccessibilityNodeInfo()
                    assertEquals(name, info.contentDescription?.toString())
                    assertEquals("android.widget.Switch", info.className?.toString())
                    assertTrue(info.isCheckable)
                    assertEquals(active, info.isChecked)
                    if (android.os.Build.VERSION.SDK_INT >= 30) assertEquals(if (active) "On" else "Off", info.stateDescription?.toString())
                }
            }
        }
    }
}
