package com.aicon.strivara.webview

import android.app.DownloadManager
import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.util.Base64
import android.webkit.CookieManager
import android.webkit.URLUtil
import android.widget.Toast
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

/**
 * Saves WebView downloads into the public Downloads folder.
 *
 * Mirrors FitBridge [ServerFileTransfer]: HTTP via [DownloadManager] (with
 * cookies), blob/base64 payloads via MediaStore (API 29+) or legacy files.
 */
class WebViewDownloadChannel(
    context: Context,
) : MethodChannel.MethodCallHandler {
    private val appContext = context.applicationContext
    private var channel: MethodChannel? = null

    fun register(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL_NAME).also {
            it.setMethodCallHandler(this)
        }
    }

    fun unregister() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            METHOD_ENQUEUE_HTTP -> {
                val url = call.argument<String>("url")
                val allowedOrigin = call.argument<String>("allowedOrigin")
                if (url.isNullOrBlank()) {
                    result.error("invalid_args", "url required", null)
                    return
                }
                if (!sameServerOrigin(url, allowedOrigin)) {
                    result.error(
                        "origin_rejected",
                        "download url is outside the configured server",
                        null,
                    )
                    return
                }
                try {
                    val name = enqueueHttp(
                        url = url,
                        userAgent = call.argument("userAgent"),
                        contentDisposition = call.argument("contentDisposition"),
                        mimeType = call.argument("mimeType"),
                    )
                    result.success(name)
                } catch (error: Exception) {
                    result.error("enqueue_failed", error.message, null)
                }
            }
            METHOD_SAVE_BYTES -> {
                val filename = call.argument<String>("filename")
                val base64 = call.argument<String>("base64")
                if (filename.isNullOrBlank() || base64 == null) {
                    result.error("invalid_args", "filename and base64 required", null)
                    return
                }
                try {
                    val payload = if (base64.isEmpty()) {
                        ByteArray(0)
                    } else {
                        Base64.decode(base64, Base64.DEFAULT)
                    }
                    val name = saveBytes(
                        filename = filename,
                        mimeType = call.argument("mimeType"),
                        payload = payload,
                    )
                    Toast.makeText(appContext, "Downloaded: $name", Toast.LENGTH_LONG).show()
                    result.success(name)
                } catch (error: Exception) {
                    Toast.makeText(appContext, "Download failed", Toast.LENGTH_LONG).show()
                    result.error("save_failed", error.message, null)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun enqueueHttp(
        url: String,
        userAgent: String?,
        contentDisposition: String?,
        mimeType: String?,
    ): String {
        val name = safeDownloadName(URLUtil.guessFileName(url, contentDisposition, mimeType))
        val request = DownloadManager.Request(Uri.parse(url)).apply {
            setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
            setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, name)
            setTitle(name)
            val mime = mimeFor(name, mimeType)
            setMimeType(mime)
            val cookie = CookieManager.getInstance().getCookie(url)
            if (!cookie.isNullOrBlank()) addRequestHeader("Cookie", cookie)
            if (!userAgent.isNullOrBlank()) addRequestHeader("User-Agent", userAgent)
        }
        val manager = appContext.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
        manager.enqueue(request)
        return name
    }

    private fun saveBytes(filename: String, mimeType: String?, payload: ByteArray): String {
        val name = safeDownloadName(filename)
        val mime = mimeFor(name, mimeType)
        return if (Build.VERSION.SDK_INT >= 29) {
            saveWithMediaStore(name, mime, payload)
        } else {
            saveOnLegacyStorage(name, payload)
        }
    }

    private fun saveWithMediaStore(name: String, mime: String, payload: ByteArray): String {
        val resolver = appContext.contentResolver
        val values = ContentValues().apply {
            put(android.provider.MediaStore.Downloads.DISPLAY_NAME, name)
            put(android.provider.MediaStore.Downloads.MIME_TYPE, mime)
            put(
                android.provider.MediaStore.Downloads.RELATIVE_PATH,
                Environment.DIRECTORY_DOWNLOADS,
            )
            put(android.provider.MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = resolver.insert(
            android.provider.MediaStore.Downloads.EXTERNAL_CONTENT_URI,
            values,
        ) ?: error("Downloads folder not writable")
        resolver.openOutputStream(uri)?.use { it.write(payload) }
            ?: error("Could not open download file")
        values.clear()
        values.put(android.provider.MediaStore.Downloads.IS_PENDING, 0)
        resolver.update(uri, values, null, null)
        return name
    }

    private fun saveOnLegacyStorage(name: String, payload: ByteArray): String {
        val dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
        if (!dir.exists()) dir.mkdirs()
        val file = uniqueFile(dir, name)
        FileOutputStream(file).use { it.write(payload) }
        return file.name
    }

    private companion object {
        private const val CHANNEL_NAME = "strivara/webview_downloads"
        private const val METHOD_ENQUEUE_HTTP = "enqueueHttp"
        private const val METHOD_SAVE_BYTES = "saveBytes"

        private fun sameServerOrigin(url: String, allowedOrigin: String?): Boolean {
            if (allowedOrigin.isNullOrBlank()) return false
            val request = Uri.parse(url)
            val allowed = Uri.parse(allowedOrigin)
            val requestScheme = request.scheme?.lowercase() ?: return false
            val allowedScheme = allowed.scheme?.lowercase() ?: return false
            if (requestScheme != "http" && requestScheme != "https") return false
            if (requestScheme != allowedScheme) return false
            val requestHost = request.host?.lowercase() ?: return false
            val allowedHost = allowed.host?.lowercase() ?: return false
            if (requestHost != allowedHost) return false
            return effectivePort(request, requestScheme) ==
                effectivePort(allowed, allowedScheme)
        }

        private fun effectivePort(uri: Uri, scheme: String): Int {
            if (uri.port != -1) return uri.port
            return if (scheme == "https") 443 else 80
        }

        private fun safeDownloadName(raw: String?): String {
            val base = raw.orEmpty()
                .substringAfterLast('/')
                .substringAfterLast('\\')
                .trim()
                .trim('"')
            val cleaned = base
                .replace(Regex("""[\\/:*?"<>|\u0000-\u001F]"""), "_")
                .trim('.', ' ')
                .take(120)
            return cleaned.ifBlank { "strivara-download" }
        }

        private fun mimeFor(name: String, reported: String?): String {
            val given = reported?.substringBefore(';')?.trim().orEmpty()
            if (given.isNotEmpty() && given != "application/octet-stream") return given
            return when (name.substringAfterLast('.', "").lowercase()) {
                "gpx" -> "application/gpx+xml"
                "tcx" -> "application/vnd.garmin.tcx+xml"
                "fit" -> "application/vnd.ant.fit"
                "zip" -> "application/zip"
                "txt" -> "text/plain"
                "jpg", "jpeg" -> "image/jpeg"
                "png" -> "image/png"
                else -> if (given.isNotEmpty()) given else "application/octet-stream"
            }
        }

        private fun uniqueFile(dir: File, name: String): File {
            val direct = File(dir, name)
            if (!direct.exists()) return direct
            val dot = name.lastIndexOf('.')
            val stem = if (dot > 0) name.substring(0, dot) else name
            val ext = if (dot > 0) name.substring(dot) else ""
            return File(dir, "$stem-${System.currentTimeMillis()}$ext")
        }
    }
}
