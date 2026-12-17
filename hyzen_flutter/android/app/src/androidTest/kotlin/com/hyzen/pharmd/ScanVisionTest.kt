package com.hyzen.pharmd

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ScanVisionTest {
    @Test fun findsPaperOnADeskAndRejectsEmptyFrames() {
        val w = 400
        val h = 480
        val pixels = IntArray(w * h) { i ->
            val x = i % w
            val y = i / w
            val onPaper = x in 44..356 && y in 36..444
            val ink = onPaper && y in 68..401 && x in 70..305 && y % 21 < 3
            if (onPaper && !ink) 0xfff9f7f2.toInt() else 0xff252632.toInt()
        }
        val gray = ScanVision.grayFromArgb(pixels, w, h, 640)
        val corners = doubleArrayOf(.11,.075,.89,.075,.89,.925,.11,.925)
        for (fast in listOf(true, false)) {
            val found = ScanVision.detect(gray, fast = fast)
            assertNotNull(found)
            assertTrue(ScanVision.validQuad(found!!.toList()))
            assertArrayEquals(corners, found.pts, .03)
        }
        assertNull(ScanVision.detect(ScanVision.Gray(200, 300, FloatArray(60000) { 220f })))
    }

    @Test fun warpedCornersPreservePageOrientationAndRejectInvalidBounds() {
        val w = 300
        val h = 400
        val red = 0xffc63230.toInt()
        val blue = 0xff1644e1.toInt()
        val green = 0xff116b32.toInt()
        val pixels = IntArray(w * h) { i ->
            val left = i % w < w / 2
            if (i / w < h / 2) {
                if (left) red else green
            } else {
                if (left) blue else -1
            }
        }
        val corners = doubleArrayOf(40.0,20.0,265.0,52.0,288.0,348.0,14.0,392.0)
        val output = ScanVision.warp(pixels, w, h, corners, 180, 240)
        assertEquals(180 * 240, output.size)
        assertEquals(red, output.first())
        assertEquals(green, output[179])
        assertEquals(blue, output[180 * 239])
        assertEquals(-1, output.last())
        assertFalse(ScanVision.validQuad(listOf(.0,.0,1.0,1.0,.0,1.0,1.0,.0)))
        assertFalse(ScanVision.validQuad(listOf(Double.NaN,.0,1.0,.0,1.0,1.0,.0,1.0)))
    }

    @Test fun scannerFiltersAffectPixelsAndRespectZeroStrength() {
        val w = 120
        val h = 80
        val orig = IntArray(w * h) { i ->
            if (i / w % 16 < 4 && i % w in 18..95) 0xff121124.toInt() else 0xffb8b0da.toInt()
        }
        fun apply(filter: String, strength: Int = 100, brightness: Int = 0, contrast: Int = 0) =
            orig.clone().also { ScanVision.enhance(it, w, h, filter, strength, brightness, contrast) }
        assertArrayEquals(orig, apply("original"))
        assertArrayEquals(orig, apply("magic", strength = 0))
        assertFalse(apply("magic").contentEquals(orig))
        assertTrue(apply("gray").all { (it and 255) == (it shr 8 and 255) && (it and 255) == (it shr 16 and 255) })
        assertEquals(setOf(0xff000000.toInt(), -1), apply("bw").toSet())
        assertTrue((apply("original",brightness=20)[0] and 255) > (orig[0] and 255))
        assertFalse(apply("original",contrast=30).contentEquals(orig))
    }
}
