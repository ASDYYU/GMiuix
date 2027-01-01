package com.gmiuix.search

import android.app.DownloadManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.gmiuix.search/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "download" -> {
                        val url = call.argument<String>("url")
                        val filename = call.argument<String>("filename") ?: "download.bin"
                        if (url == null || !isAllowedDownloadUrl(url)) {
                            result.success(mapOf("ok" to false, "message" to "只允许 https 直链"))
                        } else {
                            try {
                                val id = startDownload(url, filename)
                                result.success(mapOf("ok" to true, "id" to id))
                            } catch (e: Exception) {
                                result.success(
                                    mapOf(
                                        "ok" to false,
                                        "message" to (e.message ?: "下载器启动失败"),
                                    ),
                                )
                            }
                        }
                    }
                    "openExternal" -> {
                        val url = call.arguments as? String
                        result.success(url != null && isAllowedOpenUrl(url) && openExternal(url))
                    }
                    "openDownloads" -> {
                        result.success(openDownloads())
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isAllowedDownloadUrl(raw: String): Boolean {
        val uri = Uri.parse(raw)
        return uri.scheme?.lowercase() == "https" &&
            !uri.host.isNullOrEmpty() &&
            uri.userInfo.isNullOrEmpty()
    }

    private fun isAllowedOpenUrl(raw: String): Boolean {
        val uri = Uri.parse(raw)
        val scheme = uri.scheme?.lowercase() ?: return false
        if (scheme == "magnet") return true
        if (scheme != "https" && scheme != "http") return false
        return !uri.host.isNullOrEmpty() && uri.userInfo.isNullOrEmpty()
    }

    private fun safeFileName(raw: String): String {
        val cleaned = raw
            .replace(Regex("[\\\\/:*?\"<>|]"), "_")
            .replace(Regex("[\\u0000-\\u001f]"), "_")
            .trim()
            .trim('.')
        val name = if (cleaned.isEmpty()) "download.bin" else cleaned
        return if (name.length > 120) name.substring(0, 120) else name
    }

    private fun startDownload(url: String, rawName: String): Long {
        val filename = safeFileName(rawName)
        val manager = getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
        val request = DownloadManager.Request(Uri.parse(url))
            .setTitle(filename)
            .setDescription("GMiuix 下载")
            .setNotificationVisibility(
                DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED,
            )
            .setAllowedOverMetered(true)
            .setAllowedOverRoaming(false)
            .addRequestHeader("User-Agent", "GMiuix/2.2.3")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            request.setDestinationInExternalPublicDir(
                Environment.DIRECTORY_DOWNLOADS,
                "GMiuix/" + filename,
            )
        } else {
            request.setDestinationInExternalFilesDir(
                this,
                Environment.DIRECTORY_DOWNLOADS,
                filename,
            )
        }
        return manager.enqueue(request)
    }

    private fun openExternal(raw: String): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(raw))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openDownloads(): Boolean {
        return try {
            val intent = Intent(DownloadManager.ACTION_VIEW_DOWNLOADS)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
