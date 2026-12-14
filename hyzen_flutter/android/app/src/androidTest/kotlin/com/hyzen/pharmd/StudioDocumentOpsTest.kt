package com.hyzen.pharmd

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.pdmodel.PDPage
import com.tom_roush.pdfbox.pdmodel.PDPageContentStream
import com.tom_roush.pdfbox.pdmodel.font.PDType1Font
import com.tom_roush.pdfbox.text.PDFTextStripper
import com.tom_roush.pdfbox.pdmodel.encryption.InvalidPasswordException
import org.junit.Assert.*
import org.junit.Test
import org.junit.Before
import org.junit.runner.RunWith
import java.io.File

@RunWith(AndroidJUnit4::class)
class StudioDocumentOpsTest {
    private val context get() = InstrumentationRegistry.getInstrumentation().targetContext
    @Before fun initializePdfResourcesBeforeAnyReaderOrFontClassLoads() {
        PDFBoxResourceLoader.init(context)
    }
    private fun input(): File {
        PDFBoxResourceLoader.init(context)
        val file = File.createTempFile("hyzen_fixture_", ".pdf", context.cacheDir)
        PDDocument().use { doc ->
            repeat(2) { index ->
                val page = PDPage(); doc.addPage(page)
                PDPageContentStream(doc,page).use { stream ->
                    stream.beginText();stream.setFont(PDType1Font.HELVETICA,18f);stream.newLineAtOffset(50f,700f)
                    stream.showText("HYZEN pharmacy page ${index+1}");stream.endText()
                }
            }
            doc.save(file)
        }
        return file
    }
    @Test fun reorderExtractAndRotatePreserveSelectableText() {
        val original=input(); val checksum=original.readBytes().contentHashCode()
        val path=StudioDocumentOps(context).compose(listOf(
            mapOf("path" to original.path,"page" to 1,"rotation" to 90),
            mapOf("path" to original.path,"page" to 0,"rotation" to 0)))
        try {
            PDDocument.load(File(path)).use { doc ->
                assertEquals(2,doc.numberOfPages);assertEquals(90,doc.getPage(0).rotation)
                val text=PDFTextStripper().getText(doc)
                assertTrue(text.indexOf("page 2") < text.indexOf("page 1"))
            }
            assertEquals(checksum,original.readBytes().contentHashCode())
        } finally { original.delete();File(path).delete() }
    }

    @Test fun cropPreservesTextAndRespectsExistingRotation() {
        val source = input()
        val ops = StudioDocumentOps(context)
        val first = File(ops.compose(listOf(mapOf("path" to source.path, "page" to 0, "rotation" to 90))))
        val second = File(ops.compose(listOf(mapOf("path" to first.path, "page" to 0, "crop" to listOf(.1,.2,.75,.9), "rotation" to 90))))
        try {
            PDDocument.load(second).use { doc ->
                val page = doc.getPage(0)
                assertEquals(180, page.rotation)
                assertEquals(page.mediaBox.width * .7f, page.cropBox.width, .05f)
                assertEquals(page.mediaBox.height * .65f, page.cropBox.height, .05f)
                assertTrue(PDFTextStripper().getText(doc).contains("pharmacy"))
            }
            PDDocument.load(source).use { original ->
                assertEquals(0, original.getPage(0).rotation)
                assertEquals(original.getPage(0).mediaBox.width, original.getPage(0).cropBox.width, .05f)
            }
        } finally { source.delete(); first.delete(); second.delete() }
    }

    @Test fun mergeSourcesAllowsRepetitionWithoutChangingInputs() {
        val a = input()
        val b = input()
        val digestA = a.readBytes().contentHashCode()
        val digestB = b.readBytes().contentHashCode()
        val output = File(StudioDocumentOps(context).compose(listOf(
            mapOf("path" to b.path,"page" to 1),
            mapOf("path" to a.path,"page" to 0),
            mapOf("path" to b.path,"page" to 1,"rotation" to 270)
        )))
        try {
            PDDocument.load(output).use { doc ->
                assertEquals(3,doc.numberOfPages)
                assertEquals(listOf(0,0,270),doc.pages.map { it.rotation })
                assertEquals(listOf(2,1,2),(1..3).map { n ->
                    val stripper = PDFTextStripper().apply { startPage=n; endPage=n }
                    stripper.getText(doc).trim().last().digitToInt()
                })
            }
            assertEquals(digestA,a.readBytes().contentHashCode())
            assertEquals(digestB,b.readBytes().contentHashCode())
        } finally { a.delete(); b.delete(); output.delete() }
    }

    @Test fun invalidCropNeverModifiesSourceOrKeepsAPartialOutput() {
        val file = input()
        val before = file.readBytes()
        val original = context.cacheDir.listFiles()?.map { it.name }?.toSet()
        try {
            val result=runCatching { StudioDocumentOps(context).compose(
                listOf(mapOf("path" to file.path,"page" to 0,"crop" to listOf(.8,.3,.4,.5)))
            ) }
            assertTrue(result.exceptionOrNull() is IllegalArgumentException)
            assertArrayEquals(before,file.readBytes())
            assertEquals(original,context.cacheDir.listFiles()?.map { it.name }?.toSet())
        } finally { file.delete() }
    }

    @Test fun annotationsRemainSeparateFromPageText() {
        val original=input()
        val path=StudioDocumentOps(context).compose(listOf(mapOf("path" to original.path,"page" to 0,"annotations" to listOf(
            mapOf("tool" to "highlight","points" to listOf(listOf(.1,.2),listOf(.5,.2)),"color" to 0xFFFFFF00L,"stroke" to 3),
            mapOf("tool" to "ink","points" to listOf(listOf(.2,.3),listOf(.4,.5)),"stroke" to 2)))))
        try {
            PDDocument.load(File(path)).use { doc ->
                assertTrue(PDFTextStripper().getText(doc).contains("HYZEN"))
                val marks=doc.getPage(0).annotations
                assertEquals(2,marks.size);assertEquals("Highlight",marks[0].subtype);assertEquals("Ink",marks[1].subtype)
                assertNotNull(marks[0].appearance);assertNotNull(marks[1].appearance)
            }
        } finally { original.delete();File(path).delete() }
    }
    @Test fun highlightedStrokesFollowSegmentsOnRotatedPages() {
        val source = input()
        val mark = mapOf(
            "tool" to "highlight", "stroke" to 3, "viewWidth" to 400,
            "points" to listOf(listOf(.2, .2), listOf(.6, .3), listOf(.8, .35))
        )
        val output = File(StudioDocumentOps(context).compose(listOf(0, 90, 180, 270).map { angle ->
            mapOf("path" to source.path, "page" to 0, "rotation" to angle, "annotations" to listOf(mark))
        }))
        try {
            PDDocument.load(output).use { doc ->
                for (page in doc.pages) {
                    val highlight = page.annotations.single() as com.tom_roush.pdfbox.pdmodel.interactive.annotation.PDAnnotationTextMarkup
                    val points = highlight.quadPoints
                    assertEquals(16, points.size)
                    assertNotNull(highlight.appearance)
                    val visibleWidth = if (page.rotation % 180 == 0) page.cropBox.width else page.cropBox.height
                    val thickness = kotlin.math.hypot(points[0]-points[4], points[1]-points[5])
                    assertEquals(15f * visibleWidth / 400, thickness, .01f)
                }
            }
        } finally { output.delete(); source.delete() }
    }

    @Test fun flatMarksKeepLinesAndPlacedTextAppearances() {
        val source = android.graphics.Bitmap.createBitmap(24, 12, android.graphics.Bitmap.Config.ARGB_8888)
        val target = android.graphics.Bitmap.createBitmap(400, 600, android.graphics.Bitmap.Config.ARGB_8888)
        try {
            source.eraseColor(android.graphics.Color.BLUE)
            val data = java.io.ByteArrayOutputStream()
            source.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, data)
            target.eraseColor(android.graphics.Color.WHITE)
            val line = mapOf("tool" to "line", "stroke" to 3f, "viewWidth" to 200,
                "points" to listOf(listOf(.2, .3), listOf(.8, .3)), "color" to android.graphics.Color.RED)
            val label = mapOf("tool" to "text", "points" to listOf(listOf(.5, .5)),
                "appearance" to data.toByteArray(), "labelBounds" to listOf(.5, .5, .9, .6))
            StudioPdfMarks.paint(android.graphics.Canvas(target), listOf(line, label), 400f, 600f)
            assertEquals(android.graphics.Color.RED, target.getPixel(180, 181))
            assertEquals(android.graphics.Color.BLUE, target.getPixel(320, 345))
            assertEquals(android.graphics.Color.WHITE, target.getPixel(190, 345))
        } finally { source.recycle(); target.recycle() }
    }

    @Test fun unicodeFreeTextUsesItsOwnAppearanceOnEachPageRotation() {
        val original = input()
        val bitmap = android.graphics.Bitmap.createBitmap(120, 56, android.graphics.Bitmap.Config.ARGB_8888)
        val png = java.io.ByteArrayOutputStream()
        val label = "تحقیق · Ward 3"
        android.graphics.Canvas(bitmap).drawText(label, 2f, 24f, android.graphics.Paint().apply {
            color = android.graphics.Color.BLUE
            textSize = 16f
        })
        bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, png)
        bitmap.recycle()
        val mark = mapOf("tool" to "text", "text" to label, "appearance" to png.toByteArray(),
            "labelBounds" to listOf(.1,.2,.4,.3), "points" to listOf(listOf(.1,.2)))
        val path = StudioDocumentOps(context).compose(listOf(0,90,180,270).map {
            mapOf("path" to original.path, "page" to 0, "rotation" to it, "annotations" to listOf(mark))
        })
        try {
            PDDocument.load(File(path)).use { doc ->
                assertEquals(4, doc.numberOfPages)
                for (page in doc.pages) {
                    val annotation = page.annotations.single()
                    assertEquals("FreeText", annotation.subtype)
                    assertEquals(label, annotation.contents)
                    assertNotNull(annotation.appearance)
                    val scale = if (page.rotation % 180 == 0) .3f else .1f
                    assertEquals(page.cropBox.width * scale, annotation.rectangle.width, .01f)
                    val appearance = annotation.normalAppearanceStream
                    assertTrue(appearance.resources.xObjectNames.any { appearance.resources.isImageXObject(it) })
                }
            }
        } finally { original.delete();File(path).delete() }
    }

    @Test fun aesProtectedCopyRequiresPasswordAndLeavesOriginalReadable() {
        val original=input();val path=StudioDocumentOps(context).protect(original.path,"Fixture-Password-8")
        try {
            var rejected=false
            try { PDDocument.load(File(path)).close() } catch(_:InvalidPasswordException) { rejected=true }
            assertTrue(rejected)
            PDDocument.load(File(path),"Fixture-Password-8").use { doc ->
                assertEquals(2,doc.numberOfPages);assertTrue(doc.isEncrypted)
                assertTrue(PDFTextStripper().getText(doc).contains("pharmacy"))
            }
            PDDocument.load(original).use { assertFalse(it.isEncrypted) }
        } finally { original.delete();File(path).delete() }
    }
    @Test fun unicodePasswordAndFullLengthSurviveProtection() {
        val source = input()
        val password = "میری 2026 دستاویز"
        val ops = StudioDocumentOps(context)
        val copy = File(ops.protect(source.path, password))
        try {
            PDDocument.load(copy, password).use { doc ->
                assertTrue(doc.isEncrypted)
                assertEquals(256, doc.encryption.length)
                assertEquals(2, doc.numberOfPages)
            }
            // PDF SASLprep forbids mixed-direction text ending in digits.
            assertTrue(runCatching { ops.protect(source.path, "میری دستاویز 2026") }
                .exceptionOrNull() is IllegalArgumentException)
            assertTrue(runCatching { ops.protect(source.path, "x".repeat(128)) }
                .exceptionOrNull() is IllegalArgumentException)
            assertTrue(runCatching { ops.protect(source.path, "د".repeat(64)) }
                .exceptionOrNull() is IllegalArgumentException)
        } finally { copy.delete(); source.delete() }
    }

    @Test fun compressionPreservesTextAndDoesNotGrowTheCopy() {
        val original=input();val path=StudioDocumentOps(context).compress(original.path,"small")
        try {
            assertTrue(File(path).length()<=original.length())
            PDDocument.load(File(path)).use { assertTrue(PDFTextStripper().getText(it).contains("HYZEN")) }
        } finally { if(path!=original.path)File(path).delete();original.delete() }
    }
    @Test fun scannedImageBecomesSearchableOnDevice() {
        PDFBoxResourceLoader.init(context)
        val file=File.createTempFile("hyzen_scan_fixture_", ".pdf", context.cacheDir)
        val bitmap=android.graphics.Bitmap.createBitmap(1000,1400,android.graphics.Bitmap.Config.ARGB_8888)
        bitmap.eraseColor(android.graphics.Color.WHITE)
        val paint=android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {color=android.graphics.Color.BLACK;textSize=65f}
        android.graphics.Canvas(bitmap).drawText("HYZEN PHARMACY",80f,250f,paint)
        PDDocument().use { doc ->
            val page=PDPage();doc.addPage(page)
            PDPageContentStream(doc,page).use { it.drawImage(com.tom_roush.pdfbox.pdmodel.graphics.image.JPEGFactory.createFromImage(doc,bitmap),0f,0f,page.mediaBox.width,page.mediaBox.height) }
            doc.save(file)
        };bitmap.recycle()
        var output:String?=null
        try {
            val result=StudioDocumentOps(context).ocr(file.path);output=result["path"] as String
            assertTrue((result["text"] as String).uppercase().contains("PHARMACY"))
            PDDocument.load(File(output)).use { assertTrue(PDFTextStripper().getText(it).uppercase().contains("PHARMACY")) }
        } finally { file.delete();output?.let{File(it).delete()} }
    }
    @Test fun structuredWriterExportsFormattingTablesAndPdfText() {
        val blocks=listOf(mapOf("type" to "heading","text" to "Pharmacy notes","bold" to true),
            mapOf("type" to "paragraph","text" to "HYZEN study notes","italic" to true),
            mapOf("type" to "table","text" to "Medicine|Dose\nAspirin|75 mg"))
        val pdf=StudioRichWriter(context).write(blocks,"pdf")
        val word=StudioRichWriter(context).write(blocks,"docx")
        try {
            PDDocument.load(File(pdf)).use{assertTrue(PDFTextStripper().getText(it).contains("Pharmacy notes"))}
            java.util.zip.ZipFile(word).use{zip->
                val xml=zip.getInputStream(zip.getEntry("word/document.xml")).bufferedReader().readText()
                assertTrue(xml.contains("<w:tbl>"));assertTrue(xml.contains("<w:b/>"));assertTrue(xml.contains("<w:i/>"))
                val parser=javax.xml.parsers.DocumentBuilderFactory.newInstance().newDocumentBuilder()
                parser.parse(java.io.ByteArrayInputStream(xml.toByteArray()))
            }
        }finally{File(pdf).delete();File(word).delete()}
    }
    @Test fun galleryImageRespectsPhoneExifRotation() {
        val file=File.createTempFile("hyzen_photo_fixture_",".jpg",context.cacheDir)
        val bitmap=android.graphics.Bitmap.createBitmap(120,240,android.graphics.Bitmap.Config.ARGB_8888)
        file.outputStream().use{bitmap.compress(android.graphics.Bitmap.CompressFormat.JPEG,90,it)};bitmap.recycle()
        val exif=android.media.ExifInterface(file.path);exif.setAttribute(android.media.ExifInterface.TAG_ORIENTATION,"6");exif.saveAttributes()
        try {val oriented=StudioImages.load(file.path);try{assertEquals(240,oriented.width);assertEquals(120,oriented.height)}finally{oriented.recycle()}}
        finally{file.delete()}
    }
}
