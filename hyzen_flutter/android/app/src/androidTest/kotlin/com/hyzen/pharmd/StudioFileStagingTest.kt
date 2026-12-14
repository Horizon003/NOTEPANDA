package com.hyzen.pharmd

import android.graphics.Bitmap
import android.graphics.Color
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.pdmodel.PDPage
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File

@RunWith(AndroidJUnit4::class)
class StudioFileStagingTest {
    private val context get() = InstrumentationRegistry.getInstrumentation().targetContext
    private val staging get() = StudioFileStaging(context)
    private val folder get() = File(context.cacheDir, "workspace_imports")

    @Before fun setupResources() {
        PDFBoxResourceLoader.init(context)
    }

    @Test fun validatesBeforeHandoffAndOnlyReleasesTemporaryCopies() {
        val pdf = File.createTempFile("pick_original_", ".pdf", context.cacheDir)
        val jpg = File.createTempFile("source_", ".jpg", context.cacheDir)
        try {
            PDDocument().use { doc -> doc.addPage(PDPage()); doc.save(pdf) }
            val bitmap = Bitmap.createBitmap(92, 90, Bitmap.Config.ARGB_8888)
            bitmap.eraseColor(Color.BLUE)
            jpg.outputStream().use { bitmap.compress(Bitmap.CompressFormat.JPEG, 95, it) }
            bitmap.recycle()
            val originals = listOf(pdf, jpg, pdf)
            val staged = staging.stage(originals, { it.name }) { it.inputStream() }
            val paths = staged.map { it.getValue("path") }
            assertEquals(3, paths.distinct().size)
            for ((i, path) in paths.withIndex()) {
                assertEquals(folder, File(path).parentFile)
                assertArrayEquals(originals[i].readBytes(), File(path).readBytes())
            }
            staging.release(paths + pdf.path + jpg.path)
            assertTrue(paths.none { File(it).exists() })
            assertTrue(originals.all { it.isFile })
        } finally {
            pdf.delete()
            jpg.delete()
        }
    }

    @Test fun rejectsBadHeadersAndRemovesPreviouslyStagedFilesOnFailure() {
        val starting = folder.list()?.toSet().orEmpty()
        for (bad in listOf("not-a-pdf.pdf", "empty.jpg", "photo.png", "bad.docx", "sample.mp3")) {
            var rejected = false
            try {
                staging.stage(listOf("report.txt", bad), { it }) {
                    when (it) {
                        "report.txt" -> "Visit notes".byteInputStream()
                        "empty.jpg" -> "".byteInputStream()
                        else -> "%PDF-1.7 invalid bytes".byteInputStream()
                    }
                }
            } catch (_: Exception) {
                rejected = true
            }
            assertTrue("Invalid file accepted: $bad", rejected)
            assertEquals(starting, folder.list()?.toSet().orEmpty())
        }
    }
}
