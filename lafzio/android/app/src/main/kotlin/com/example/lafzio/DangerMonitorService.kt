package com.example.lafzio

import android.Manifest
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

class DangerMonitorService : Service() {
    companion object {
        @Volatile
        var isRunning: Boolean = false
            private set

        private val mainHandler = Handler(Looper.getMainLooper())
        private var alertListener: ((Map<String, Any>) -> Unit)? = null
        private var bgStateListener: ((Boolean) -> Unit)? = null

        fun setListeners(
            onAlert: ((Map<String, Any>) -> Unit)?,
            onBgStateChanged: ((Boolean) -> Unit)?,
        ) {
            alertListener = onAlert
            bgStateListener = onBgStateChanged
        }

        fun emitLiveAlert(payload: Map<String, Any>): Boolean {
            val listener = alertListener ?: return false
            mainHandler.post { listener.invoke(payload) }
            return true
        }

        fun emitBgStateChanged(enabled: Boolean) {
            val listener = bgStateListener ?: return
            mainHandler.post { listener.invoke(enabled) }
        }
    }

    private var flutterEngine: FlutterEngine? = null
    private var bgChannel: MethodChannel? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var audioThread: Thread? = null

    @Volatile
    private var capturing = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForegroundCompat()

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            DangerAlertNotifier.setFlutterBgEnabled(this, false)
            emitBgStateChanged(false)
            stopSelf()
            return START_NOT_STICKY
        }

        if (isRunning && flutterEngine != null) {
            return START_STICKY
        }

        isRunning = true
        acquireCpuWakeLock()
        startHeadlessEngine()
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        stopAudioCapture()
        flutterEngine?.destroy()
        flutterEngine = null
        bgChannel = null
        releaseCpuWakeLock()
        super.onDestroy()
    }

    private fun startForegroundCompat() {
        val notif = DangerAlertNotifier.buildMonitorNotification(this)
        val fgsType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
        } else {
            0
        }
        ServiceCompat.startForeground(
            this,
            DangerAlertNotifier.NOTIF_ID_MONITOR,
            notif,
            fgsType,
        )
    }

    private fun acquireCpuWakeLock() {
        if (wakeLock?.isHeld == true) return
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        try {
            wakeLock = pm.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "lafzio:danger_monitor_cpu",
            ).apply {
                setReferenceCounted(false)
                acquire()
            }
        } catch (_: Exception) {}
    }

    private fun releaseCpuWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {}
        wakeLock = null
    }

    private fun startHeadlessEngine() {
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(applicationContext)
            loader.ensureInitializationComplete(applicationContext, null)

            // No auto-registered UI/WebRTC/Firebase plugins: YAMNet uses pure FFI + assets.
            val engine = FlutterEngine(applicationContext, null, false)
            flutterEngine = engine

            val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "com.lafzio.danger_bg")
            bgChannel = channel
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "ready" -> {
                        startAudioCapture()
                        result.success(null)
                    }
                    "onDangerDetected" -> {
                        val type = call.argument<String>("type") ?: "siren"
                        val title = call.argument<String>("title") ?: "Danger Sound"
                        val subtitle = call.argument<String>("subtitle") ?: ""
                        val rawLabel = call.argument<String>("raw_label") ?: title
                        val confidence = call.argument<Double>("confidence") ?: 0.0
                        val timestampMs = call.argument<Number>("timestamp_ms")?.toLong()
                            ?: System.currentTimeMillis()
                        DangerAlertNotifier.showDangerAlert(
                            context = applicationContext,
                            type = type,
                            title = title,
                            subtitle = subtitle,
                            rawLabel = rawLabel,
                            confidence = confidence,
                            timestampMs = timestampMs,
                        )
                        result.success(null)
                    }
                    "onError" -> result.success(null)
                    else -> result.notImplemented()
                }
            }

            engine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(
                    loader.findAppBundlePath(),
                    "dangerMonitorBackgroundMain",
                ),
            )
        } catch (_: Exception) {
            stopSelf()
        }
    }

    private fun startAudioCapture() {
        if (capturing) return
        capturing = true
        audioThread = Thread(
            {
                var record: AudioRecord? = null
                try {
                    val sampleRate = 16000
                    val minBuf = AudioRecord.getMinBufferSize(
                        sampleRate,
                        AudioFormat.CHANNEL_IN_MONO,
                        AudioFormat.ENCODING_PCM_16BIT,
                    )
                    val bufferSize = maxOf(minBuf * 2, 6400)
                    record = AudioRecord(
                        MediaRecorder.AudioSource.MIC,
                        sampleRate,
                        AudioFormat.CHANNEL_IN_MONO,
                        AudioFormat.ENCODING_PCM_16BIT,
                        bufferSize,
                    )
                    if (record.state != AudioRecord.STATE_INITIALIZED) {
                        return@Thread
                    }
                    record.startRecording()

                    val chunk = ByteArray(3200) // 100 ms @ 16 kHz mono 16-bit
                    while (capturing && isRunning) {
                        val read = record.read(chunk, 0, chunk.size)
                        if (read > 0) {
                            val bytes = chunk.copyOf(read)
                            mainHandler.post {
                                if (capturing && isRunning) {
                                    bgChannel?.invokeMethod("processPcm", bytes)
                                }
                            }
                        } else if (read < 0) {
                            break
                        }
                    }
                } catch (_: SecurityException) {
                    DangerAlertNotifier.setFlutterBgEnabled(applicationContext, false)
                    emitBgStateChanged(false)
                } catch (_: Exception) {
                } finally {
                    try {
                        record?.stop()
                    } catch (_: Exception) {}
                    try {
                        record?.release()
                    } catch (_: Exception) {}
                }
            },
            "lafzio-danger-audio",
        ).apply { start() }
    }

    private fun stopAudioCapture() {
        capturing = false
        try {
            audioThread?.join(400)
        } catch (_: Exception) {}
        audioThread = null
    }
}
