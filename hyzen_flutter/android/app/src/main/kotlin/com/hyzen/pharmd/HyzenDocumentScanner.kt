package com.hyzen.pharmd

import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** NotePanda's own camera Activity is the only scanner entry point. */
class HyzenDocumentScanner(private val activity: MainActivity, messenger: BinaryMessenger) {
    private val store = ScanDraftStore(activity)
    private var pending: MethodChannel.Result? = null
    private var active = false
    private val channel = MethodChannel(messenger, "com.hyzen.pharmd/document_scanner")
    private val cameraChannel = MethodChannel(messenger, "com.hyzen.pharmd/camera_pages")
    private val customCode = 8893
    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "scan") { result.notImplemented(); return@setMethodCallHandler }
            if (active) { result.error("busy", "Finish the current scan first.", null); return@setMethodCallHandler }
            if (store.pages().size >= 30) { result.error("limit", "Save these 30 pages before scanning more.", null); return@setMethodCallHandler }
            try {
                pending = result
                active = true
                store.beginScan()
                activity.startActivityForResult(Intent(activity, HyzenScannerActivity::class.java), customCode)
            } catch (_: Exception) {
                pending = null; active = false; store.acknowledge()
                result.error("scanner_unavailable", "NotePanda camera unavailable. Retry or add gallery images.", null)
            }
        }
    }

    fun receive(code: Int, resultCode: Int, @Suppress("UNUSED_PARAMETER") intent: Intent?): Boolean {
        if (code != customCode) return false
        // Recover already saved pages even if Flutter's old callback was lost.
        val result = pending
        pending = null; active = false
        store.acknowledge()
        when (resultCode) {
            HyzenScannerActivity.RESULT_DENIED -> result?.error("camera_permission", "Allow NotePanda camera access in Settings or add gallery images.", null)
            HyzenScannerActivity.RESULT_UNAVAILABLE -> result?.error("scanner_unavailable", "NotePanda camera unavailable. Retry or add gallery images.", null)
            else -> result?.success(store.pages())
        }
        cameraChannel.invokeMethod("draftReady", null)
        return true
    }

    fun close() { pending = null; channel.setMethodCallHandler(null) }
}
