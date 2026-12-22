package com.quba.app

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.pm.PackageManager
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    /** Adhan voice preview (Settings). Separate from the Quran player. */
    private var preview: MediaPlayer? = null
    private var previewChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        previewChannel = MethodChannel(messenger, "quba/adhan_preview").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> result.success(playPreview(call.argument<String>("name")))
                    "stop" -> {
                        stopPreview()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(messenger, "quba/adhan_alarm").setMethodCallHandler { call, result ->
            when (call.method) {
                "schedule" -> {
                    val raw = call.argument<List<Any?>>("items") ?: emptyList()
                    val items = ArrayList<org.json.JSONObject>()
                    for (r in raw) {
                        val m = r as? Map<*, *> ?: continue
                        val at = (m["at"] as? Number)?.toLong() ?: continue
                        items.add(
                            org.json.JSONObject()
                                .put("at", at)
                                .put("raw", m["raw"] as? String ?: "")
                                .put("title", m["title"] as? String ?: "")
                                .put("body", m["body"] as? String ?: "")
                                .put("prayer", m["prayer"] as? String ?: "")
                                .put("time", m["time"] as? String ?: "")
                        )
                    }
                    result.success(AdhanAlarm.schedule(this, items))
                }
                "setUi" -> {
                    val raw = call.argument<Map<String, Any?>>("ui") ?: emptyMap()
                    val ui = HashMap<String, String>()
                    for ((k, v) in raw) if (v is String) ui[k] = v
                    AdhanAlarm.setUi(this, ui)
                    result.success(true)
                }
                "countdown" -> {
                    val raw = call.argument<List<Any?>>("items") ?: emptyList()
                    val items = ArrayList<org.json.JSONObject>()
                    for (r in raw) {
                        val m = r as? Map<*, *> ?: continue
                        val at = (m["at"] as? Number)?.toLong() ?: continue
                        items.add(
                            org.json.JSONObject()
                                .put("at", at)
                                .put("title", m["title"] as? String ?: "")
                                .put("body", m["body"] as? String ?: "")
                        )
                    }
                    result.success(
                        PrayerCountdown.schedule(
                            this,
                            items,
                            call.argument<String>("channelName") ?: "",
                            call.argument<String>("channelDesc") ?: ""
                        )
                    )
                }
                "countdownDisable" -> {
                    PrayerCountdown.disable(this)
                    result.success(true)
                }
                "test" -> {
                    val item = org.json.JSONObject()
                        .put("at", call.argument<Number>("at")?.toLong() ?: 0L)
                        .put("raw", call.argument<String>("raw") ?: "")
                        .put("title", call.argument<String>("title") ?: "")
                        .put("body", call.argument<String>("body") ?: "")
                        .put("prayer", call.argument<String>("prayer") ?: "")
                        .put("time", call.argument<String>("time") ?: "")
                    result.success(AdhanAlarm.scheduleTest(this, item))
                }
                "disable" -> {
                    AdhanAlarm.disable(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, "quba/silent").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasAccess" -> result.success(SilentMode.hasAccess(this))
                "openAccessSettings" -> {
                    var opened = false
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        try {
                            startActivity(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                            opened = true
                        } catch (_: Exception) {
                        }
                    }
                    result.success(opened)
                }
                "schedule" -> {
                    val raw = call.argument<List<Any?>>("windows") ?: emptyList()
                    val windows = ArrayList<LongArray>()
                    for (w in raw) {
                        val pair = w as? List<*> ?: continue
                        if (pair.size != 2) continue
                        val start = (pair[0] as? Number)?.toLong() ?: continue
                        val end = (pair[1] as? Number)?.toLong() ?: continue
                        windows.add(longArrayOf(start, end))
                    }
                    SilentMode.schedule(this, windows, call.argument<String>("mode") ?: "vibrate")
                    result.success(windows.size)
                }
                "disable" -> {
                    SilentMode.disable(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        // Security hardening (2026-12-22): report this install's signing
        // certificate SHA-256 so Dart can warn if the APK was modified
        // and re-signed by someone else.
        MethodChannel(messenger, "quba/security").setMethodCallHandler { call, result ->
            when (call.method) {
                "signingCertSha256" -> result.success(signingCertSha256())
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "quba/power")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isIgnoringBatteryOptimizations" -> result.success(isIgnoring())
                    "requestIgnoreBatteryOptimizations" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || isIgnoring()) {
                            result.success(true)
                        } else {
                            try {
                                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                                intent.data = Uri.parse("package:$packageName")
                                startActivity(intent)
                                result.success(false)
                            } catch (e: Exception) {
                                try {
                                    startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                                } catch (_: Exception) {}
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun playPreview(name: String?): Boolean {
        stopPreview()
        if (name.isNullOrEmpty()) return false
        val id = resources.getIdentifier(name, "raw", packageName)
        if (id == 0) return false
        return try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            val afd = resources.openRawResourceFd(id)
            try {
                mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            } finally {
                afd.close()
            }
            mp.setOnCompletionListener {
                stopPreview()
                previewChannel?.invokeMethod("onComplete", null)
            }
            mp.prepare()
            mp.start()
            preview = mp
            true
        } catch (_: Exception) {
            stopPreview()
            false
        }
    }

    private fun stopPreview() {
        val mp = preview ?: return
        preview = null
        try {
            mp.stop()
        } catch (_: Exception) {
        }
        try {
            mp.release()
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        stopPreview()
        super.onDestroy()
    }

    private fun signingCertSha256(): String? {
        return try {
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                packageManager.getPackageInfo(
                    packageName, PackageManager.GET_SIGNING_CERTIFICATES
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(
                    packageName, PackageManager.GET_SIGNATURES
                )
            }
            val certs = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.signingInfo?.apkContentsSigners
            } else {
                @Suppress("DEPRECATION") info.signatures
            }
            val first = certs?.firstOrNull() ?: return null
            MessageDigest.getInstance("SHA-256").digest(first.toByteArray())
                .joinToString("") { "%02x".format(it) }
        } catch (_: Exception) {
            null
        }
    }

    private fun isIgnoring(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }
}
