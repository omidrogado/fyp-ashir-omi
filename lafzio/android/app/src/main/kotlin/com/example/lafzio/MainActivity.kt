package com.example.lafzio

import android.content.Intent
import android.graphics.Bitmap
import android.media.AudioAttributes
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import android.webkit.MimeTypeMap
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

class MainActivity : FlutterActivity() {
    companion object {
        @Volatile
        var isResumed: Boolean = false
            private set
    }

    private val soundChannelName = "com.lafzio.sounds"
    private val callChannelName = "com.lafzio.calls"
    private val dangerChannelName = "com.lafzio.danger"
    private val mediaChannelName = "com.lafzio.media"
    private var ringtonePlayer: MediaPlayer? = null
    private var callChannel: MethodChannel? = null
    private var dangerChannel: MethodChannel? = null
    private var pendingCallAction: Map<String, String>? = null
    private var pendingDangerAlert: Map<String, Any>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractCallIntent(intent, emitLive = false)
        extractDangerIntent(intent, emitLive = false)
    }

    override fun onResume() {
        super.onResume()
        isResumed = true
    }

    override fun onPause() {
        isResumed = false
        super.onPause()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractCallIntent(intent, emitLive = true)
        extractDangerIntent(intent, emitLive = true)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, soundChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playMessageTone" -> {
                        playMessageTone()
                        result.success(null)
                    }
                    "startRingtone" -> {
                        startRingtone()
                        result.success(null)
                    }
                    "stopRingtone" -> {
                        stopRingtone()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        callChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, callChannelName).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPendingCallAction" -> {
                        val action = pendingCallAction
                        pendingCallAction = null
                        result.success(action)
                    }
                    "hasPendingCallAction" -> {
                        result.success(pendingCallAction != null)
                    }
                    "cancelIncomingCall" -> {
                        val callId = call.argument<String>("call_id")
                        IncomingCallNotifier.cancel(this@MainActivity, callId)
                        result.success(null)
                    }
                    "showMissedCall" -> {
                        val callId = call.argument<String>("call_id") ?: ""
                        val callerId = call.argument<String>("caller_id") ?: ""
                        val callerName = call.argument<String>("caller_name") ?: "Lafzio User"
                        val avatarUrl = call.argument<String>("avatar_url")
                        Thread {
                            IncomingCallNotifier.showMissedCall(
                                context = applicationContext,
                                callId = callId,
                                callerId = callerId,
                                callerName = callerName,
                                callerAvatarUrl = avatarUrl,
                            )
                        }.start()
                        result.success(null)
                    }
                    "setCallScreenActive" -> {
                        val active = call.argument<Boolean>("active") ?: false
                        setLockScreenCallMode(active)
                        result.success(null)
                    }
                    "canUseFullScreenIntent" -> {
                        result.success(IncomingCallNotifier.canUseFullScreenIntent(this@MainActivity))
                    }
                    "openFullScreenIntentSettings" -> {
                        val packageUri = Uri.parse("package:$packageName")
                        if (Build.VERSION.SDK_INT >= 34) {
                            try {
                                startActivity(
                                    Intent(
                                        Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                        packageUri,
                                    ),
                                )
                                result.success(null)
                                return@setMethodCallHandler
                            } catch (_: Exception) {}
                        }
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    packageUri,
                                ),
                            )
                        } catch (_: Exception) {}
                        result.success(null)
                    }
                    "saveAuthContext" -> {
                        val url = call.argument<String>("url") ?: ""
                        val anonKey = call.argument<String>("anon_key") ?: ""
                        val jwt = call.argument<String>("jwt") ?: ""
                        val refresh = call.argument<String>("refresh_token") ?: ""
                        if (url.isNotEmpty() && anonKey.isNotEmpty() && jwt.isNotEmpty()) {
                            IncomingCallNotifier.saveAuthContext(this@MainActivity, url, anonKey, jwt, refresh)
                        }
                        result.success(null)
                    }
                    "clearAuthContext" -> {
                        IncomingCallNotifier.clearAuthContext(this@MainActivity)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        dangerChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, dangerChannelName).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "startBackgroundMonitor" -> {
                        try {
                            ContextCompat.startForegroundService(
                                this@MainActivity,
                                Intent(this@MainActivity, DangerMonitorService::class.java),
                            )
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "stopBackgroundMonitor" -> {
                        stopService(Intent(this@MainActivity, DangerMonitorService::class.java))
                        result.success(null)
                    }
                    "isBackgroundMonitorRunning" -> {
                        result.success(DangerMonitorService.isRunning)
                    }
                    "hasPendingDangerAlert" -> {
                        result.success(pendingDangerAlert != null)
                    }
                    "getPendingDangerAlert" -> {
                        val pending = pendingDangerAlert
                        pendingDangerAlert = null
                        result.success(pending)
                    }
                    "getDangerHistory" -> {
                        result.success(DangerAlertNotifier.getHistoryList(this@MainActivity))
                    }
                    "appendDangerHistory" -> {
                        val type = call.argument<String>("type") ?: "siren"
                        val rawLabel = call.argument<String>("raw_label") ?: "Hazard"
                        val confidence = call.argument<Double>("confidence") ?: 0.0
                        val ts = call.argument<Number>("timestamp_ms")?.toLong()
                            ?: System.currentTimeMillis()
                        DangerAlertNotifier.appendHistory(this@MainActivity, type, rawLabel, confidence, ts)
                        result.success(null)
                    }
                    "setDangerLockMode" -> {
                        val active = call.argument<Boolean>("active") ?: false
                        setLockScreenCallMode(active)
                        if (!active) {
                            DangerAlertNotifier.cancelAlertNotification(this@MainActivity)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        DangerMonitorService.setListeners(
            onAlert = { payload ->
                dangerChannel?.invokeMethod("onDangerEvent", payload)
            },
            onBgStateChanged = { enabled ->
                dangerChannel?.invokeMethod("onBackgroundStateChanged", enabled)
            },
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, mediaChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "extractVideoInfo" -> {
                        val path = call.argument<String>("path") ?: ""
                        if (path.isEmpty()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            val info = extractVideoInfo(path)
                            runOnUiThread { result.success(info) }
                        }.start()
                    }
                    "openDocument" -> {
                        val url = call.argument<String>("url") ?: ""
                        val name = call.argument<String>("name") ?: "document"
                        if (url.isEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        Thread {
                            val ok = openDocumentOnDevice(url, name)
                            runOnUiThread { result.success(ok) }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun extractVideoInfo(path: String): Map<String, Any>? {
        val retriever = MediaMetadataRetriever()
        return try {
            if (path.startsWith("http://") || path.startsWith("https://")) {
                retriever.setDataSource(path, HashMap())
            } else {
                retriever.setDataSource(path)
            }
            val durMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull() ?: 0L
            val frame = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                retriever.getScaledFrameAtTime(
                    0L,
                    MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                    540,
                    540,
                )
            } else {
                retriever.getFrameAtTime(0L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            }
            val out = ByteArrayOutputStream()
            frame?.compress(Bitmap.CompressFormat.JPEG, 80, out)
            frame?.recycle()
            mapOf(
                "thumb" to out.toByteArray(),
                "duration_secs" to (durMs / 1000L).toInt().coerceAtLeast(0),
            )
        } catch (_: Exception) {
            null
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {}
        }
    }

    private fun openDocumentOnDevice(urlOrPath: String, rawName: String): Boolean {
        return try {
            val safeName = rawName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            val file: File = if (urlOrPath.startsWith("http://") || urlOrPath.startsWith("https://")) {
                val dir = File(cacheDir, "lafzio_docs").apply { mkdirs() }
                val target = File(dir, safeName)
                if (!target.exists() || target.length() == 0L) {
                    val conn = (URL(urlOrPath).openConnection() as HttpURLConnection).apply {
                        connectTimeout = 10000
                        readTimeout = 15000
                    }
                    if (conn.responseCode !in 200..299) {
                        conn.disconnect()
                        return false
                    }
                    conn.inputStream.use { input ->
                        target.outputStream().use { output -> input.copyTo(output) }
                    }
                    conn.disconnect()
                }
                target
            } else {
                File(urlOrPath)
            }
            if (!file.exists()) return false

            val ext = file.extension.lowercase()
            val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "*/*"
            val contentUri = FileProvider.getUriForFile(
                this,
                "$packageName.lafzio.fileprovider",
                file,
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(contentUri, mime)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun setLockScreenCallMode(enabled: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(enabled)
            setTurnScreenOn(enabled)
        }
        if (enabled) {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        } else {
            @Suppress("DEPRECATION")
            window.clearFlags(
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
    }

    private fun extractCallIntent(intent: Intent?, emitLive: Boolean) {
        if (intent == null) return
        val action = intent.getStringExtra(IncomingCallNotifier.EXTRA_ACTION) ?: return
        val callId = intent.getStringExtra(IncomingCallNotifier.EXTRA_CALL_ID) ?: ""
        val callerId = intent.getStringExtra(IncomingCallNotifier.EXTRA_CALLER_ID) ?: ""
        val callerName = intent.getStringExtra(IncomingCallNotifier.EXTRA_CALLER_NAME) ?: "Lafzio User"

        // Clear extras so activity recreation does not replay stale actions
        intent.removeExtra(IncomingCallNotifier.EXTRA_ACTION)

        if (action != IncomingCallNotifier.ACTION_OPEN_CALLS) {
            setLockScreenCallMode(true)
            IncomingCallNotifier.cancel(this, callId)
        }
        val payload = mapOf(
            "action" to action,
            "call_id" to callId,
            "caller_id" to callerId,
            "caller_name" to callerName,
        )
        if (emitLive && callChannel != null) {
            callChannel?.invokeMethod("onCallNotificationAction", payload)
        } else {
            pendingCallAction = payload
        }
    }

    private fun extractDangerIntent(intent: Intent?, emitLive: Boolean) {
        if (intent == null) return
        val action = intent.getStringExtra(DangerAlertNotifier.EXTRA_ACTION) ?: return
        if (action != DangerAlertNotifier.ACTION_OPEN) return
        val type = intent.getStringExtra(DangerAlertNotifier.EXTRA_TYPE) ?: "siren"
        val rawLabel = intent.getStringExtra(DangerAlertNotifier.EXTRA_RAW_LABEL) ?: "Hazard"
        val confidence = intent.getDoubleExtra(DangerAlertNotifier.EXTRA_CONFIDENCE, 0.9)
        val ts = intent.getLongExtra(DangerAlertNotifier.EXTRA_TIMESTAMP_MS, System.currentTimeMillis())

        intent.removeExtra(DangerAlertNotifier.EXTRA_ACTION)
        setLockScreenCallMode(true)
        DangerAlertNotifier.cancelAlertNotification(this)

        val payload = mapOf<String, Any>(
            "type" to type,
            "raw_label" to rawLabel,
            "confidence" to confidence,
            "timestamp_ms" to ts,
            "from_lock_or_bg" to true,
        )
        if (emitLive && dangerChannel != null) {
            dangerChannel?.invokeMethod("onDangerEvent", payload)
        } else {
            pendingDangerAlert = payload
        }
    }

    private fun playMessageTone() {
        try {
            val mp = MediaPlayer.create(this, R.raw.msg_tone) ?: return
            mp.setOnCompletionListener { player -> player.release() }
            mp.start()
        } catch (_: Exception) {}
    }

    private fun startRingtone() {
        stopRingtone()
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            val afd = resources.openRawResourceFd(R.raw.call_ringtone) ?: return
            mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            mp.isLooping = true
            mp.prepare()
            mp.start()
            ringtonePlayer = mp
        } catch (_: Exception) {}
    }

    private fun stopRingtone() {
        try {
            ringtonePlayer?.stop()
            ringtonePlayer?.release()
        } catch (_: Exception) {
        } finally {
            ringtonePlayer = null
        }
    }

    override fun onDestroy() {
        DangerMonitorService.setListeners(null, null)
        stopRingtone()
        super.onDestroy()
    }
}
