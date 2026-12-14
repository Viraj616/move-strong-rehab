package com.viraj.movestrong

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Write only to a dedicated document the user creates in Google Drive. */
class ReviewFile(private val activity: Activity) {
    companion object {
        const val REQUEST = 713
        private val writer = Executors.newSingleThreadExecutor()
        private const val WRITE = Intent.FLAG_GRANT_WRITE_URI_PERMISSION
    }
    private val settings = activity.getSharedPreferences("review-destination", Context.MODE_PRIVATE)
    private val resolver = activity.contentResolver
    private var picker: MethodChannel.Result? = null

    private fun status() = mapOf(
        "connected" to settings.contains("uri"),
        "lastWrite" to settings.getLong("lastWrite", 0),
        "pending" to settings.getBoolean("pending", false)
    )

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "move_strong/review")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(status())
                    "connect" -> {
                        if (picker != null || settings.contains("uri")) {
                            result.error("busy", "Review file already selected.", null)
                        } else {
                            picker = result
                            try {
                                activity.startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "text/plain"
                                    addFlags(WRITE or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                                    putExtra(Intent.EXTRA_TITLE, "Move Strong weekly review.txt")
                                }, REQUEST)
                            } catch (e: Exception) {
                                picker = null
                                result.error("picker", "Open Google Drive on this phone first.", null)
                            }
                        }
                    }
                    "disconnect" -> {
                        val previous = settings.getString("uri", null)
                        settings.edit().clear().commit()
                        if (previous != null) runCatching {
                            resolver.releasePersistableUriPermission(Uri.parse(previous), WRITE)
                        }
                        result.success(status())
                    }
                    "sync" -> {
                        val destination = settings.getString("uri", null)
                        if (destination == null) {
                            result.success(status())
                        } else {
                            val body = call.arguments as String
                            settings.edit().putBoolean("pending", true).apply()
                            writer.execute {
                                var success = false
                                try {
                                    if (destination == settings.getString("uri", null)) {
                                        val uri = Uri.parse(destination)
                                        val stream = resolver.openOutputStream(uri, "wt")
                                            ?: error("Cannot write document")
                                        stream.bufferedWriter(Charsets.UTF_8).use { it.write(body) }
                                        success = true
                                    }
                                } catch (_: Exception) {
                                    // Never include medical data, account details or document URIs in errors.
                                }
                                activity.runOnUiThread {
                                    if (destination == settings.getString("uri", null)) {
                                        if (success) settings.edit().putLong("lastWrite", System.currentTimeMillis())
                                            .putBoolean("pending", false).apply()
                                        else settings.edit().putBoolean("pending", true).apply()
                                    }
                                    result.success(status())
                                }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    fun onPicked(resultCode: Int, data: Intent?) {
        val reply = picker ?: return
        picker = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            reply.success(status())
            return
        }
        if (uri.scheme != "content" || uri.authority != "com.google.android.apps.docs.storage") {
            reply.error("provider", "Choose your own Google Drive, not phone storage.", null)
            return
        }
        try {
            resolver.takePersistableUriPermission(uri, WRITE)
            check(settings.edit().putString("uri", uri.toString()).putBoolean("pending", true).commit())
            reply.success(status())
        } catch (_: Exception) {
            reply.error("permission", "Drive did not grant ongoing access. Reconnect to try again.", null)
        }
    }
}
