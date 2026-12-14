package com.hyzen.pharmd

import android.content.Context
import android.graphics.BitmapFactory
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.io.MemoryUsageSetting
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.pdmodel.encryption.InvalidPasswordException
import java.io.File
import java.io.InputStream
import java.util.zip.ZipFile

/** Staging belongs only to the native file picker. No tool consumes these
 * paths. The repository copies them into Workspace before release. */
internal class StudioFileStaging(private val context: Context) {
    private val folder = File(context.cacheDir, "workspace_imports")
    private val available = setOf("pdf","jpg","jpeg","png","webp","txt","md","rtf","docx","pptx")

    fun <T> stage(files: List<T>, nameOf: (T) -> String, read: (T) -> InputStream?): List<Map<String, String>> {
        require(files.size <= 20) { "Choose at most 20 files." }
        check(folder.isDirectory || folder.mkdirs()) { "Cannot prepare file storage." }
        val cutoff = System.currentTimeMillis() - 24 * 60 * 60 * 1000L
        folder.listFiles()?.filter { it.name.startsWith("pick_") && it.lastModified() < cutoff }
            ?.forEach { it.delete() }
        val pending = mutableListOf<File>()
        try {
            return files.map { source ->
                val name = nameOf(source)
                val ext = name.substringAfterLast('.', "").lowercase()
                require(ext in available) { "Choose a PDF, image, text, DOCX or PPTX file." }
                val copy = File.createTempFile("pick_", ".$ext", folder)
                pending.add(copy)
                (read(source) ?: error("Could not read $name.")).use { input ->
                    copy.outputStream().use { target ->
                        val buffer = ByteArray(65536)
                        var size = 0L
                        while (true) {
                            val count = input.read(buffer)
                            if (count < 0) break
                            size += count
                            require(size <= 150L * 1024 * 1024) { "Files must be 150 MB or smaller." }
                            target.write(buffer, 0, count)
                        }
                        require(size > 0) { "The selected file is empty." }
                    }
                }
                validate(copy, ext)
                mapOf("name" to name, "path" to copy.absolutePath)
            }
        } catch (cause: Exception) {
            pending.forEach { it.delete() }
            throw cause
        }
    }

    private fun validate(copy: File, extension: String) {
        when (extension) {
            "pdf" -> {
                PDFBoxResourceLoader.init(context.applicationContext)
                val memory = MemoryUsageSetting.setupMixed(8L * 1024 * 1024).setTempDir(context.cacheDir)
                try {
                    PDDocument.load(copy, memory).use { doc ->
                        require(doc.numberOfPages > 0) { "The PDF has no pages." }
                    }
                } catch (_: InvalidPasswordException) {
                    // Preserve a valid locked original for sharing. Processing
                    // tools will report that locked pages are unavailable.
                } catch (_: java.io.IOException) {
                    throw IllegalArgumentException("Choose a readable PDF.")
                }
            }
            "png", "jpeg", "jpg", "webp" -> {
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(copy.path, bounds)
                val expected = if (extension == "jpg") "jpeg" else extension
                require(bounds.outWidth > 0 && bounds.outHeight > 0 && bounds.outMimeType == "image/$expected") {
                    "Choose a valid JPEG, PNG or WebP file."
                }
            }
            "docx", "pptx" -> ZipFile(copy).use { zip ->
                val main = if (extension == "docx") "word/document.xml" else "ppt/presentation.xml"
                require(zip.getEntry(main) != null && zip.getEntry("[Content_Types].xml") != null) {
                    "Choose a valid Office file."
                }
            }
            else -> {
                val chunk = ByteArray(4096)
                val size = copy.inputStream().use { it.read(chunk) }
                val utf16 = size >= 2 && ((chunk[0].toInt() == -1 && chunk[1].toInt() == -2) ||
                    (chunk[0].toInt() == -2 && chunk[1].toInt() == -1))
                require(utf16 || (0 until size).none { chunk[it].toInt() == 0 }) { "Choose a readable text file." }
            }
        }
    }

    fun release(paths: List<String>) {
        val allowed = folder.canonicalFile
        for (path in paths) {
            val file = File(path).canonicalFile
            if (file.parentFile == allowed && file.name.startsWith("pick_") && file.isFile) {
                file.delete()
            }
        }
    }
}
