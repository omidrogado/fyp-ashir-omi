package com.example.lafzio

import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject

object DangerAlertNotifier {
    const val MONITOR_CHANNEL_ID = "lafzio_danger_monitor_v1"
    const val ALERT_CHANNEL_ID = "lafzio_danger_alerts_v2"
    const val NOTIF_ID_MONITOR = 3001
    const val NOTIF_ID_ALERT = 3002

    const val EXTRA_ACTION = "lafzio_danger_action"
    const val EXTRA_TYPE = "lafzio_danger_type"
    const val EXTRA_RAW_LABEL = "lafzio_danger_raw_label"
    const val EXTRA_CONFIDENCE = "lafzio_danger_confidence"
    const val EXTRA_TIMESTAMP_MS = "lafzio_danger_timestamp_ms"

    const val ACTION_OPEN = "open_danger_alert"
    const val ACTION_TURN_OFF_MONITOR = "com.example.lafzio.ACTION_TURN_OFF_DANGER_MONITOR"
    const val ACTION_DISMISS_ALERT = "com.example.lafzio.ACTION_DISMISS_DANGER_ALERT"

    private const val PREFS_NAME = "lafzio_danger_prefs"
    private const val KEY_HISTORY = "history_json"
    private const val FLUTTER_PREFS = "FlutterSharedPreferences"
    private const val KEY_FLUTTER_BG_ENABLED = "flutter.danger_bg_enabled"

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (mgr.getNotificationChannel(MONITOR_CHANNEL_ID) == null) {
            val monitorChannel = NotificationChannel(
                MONITOR_CHANNEL_ID,
                "Background Sound Monitoring",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Shows while Lafzio listens in the background for sirens, alarms, and hazards."
                setShowBadge(false)
            }
            mgr.createNotificationChannel(monitorChannel)
        }

        if (mgr.getNotificationChannel(ALERT_CHANNEL_ID) == null) {
            val alarmSound = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val alertChannel = NotificationChannel(
                ALERT_CHANNEL_ID,
                "Danger Sound Alerts",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Urgent alerts when hazardous surrounding sounds are detected, even on a locked screen."
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 450, 150, 450, 150, 650)
                setSound(alarmSound, attrs)
                setBypassDnd(true)
            }
            mgr.createNotificationChannel(alertChannel)
        }
    }

    fun buildMonitorNotification(context: Context): Notification {
        ensureChannels(context)
        val openAppIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPending = PendingIntent.getActivity(
            context,
            301,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val stopIntent = Intent(context, DangerAlertActionReceiver::class.java).apply {
            action = ACTION_TURN_OFF_MONITOR
        }
        val stopPending = PendingIntent.getBroadcast(
            context,
            302,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        return NotificationCompat.Builder(context, MONITOR_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Lafzio Sound Alerts active")
            .setContentText("Listening 24/7 for sirens, alarms & hazards")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(openPending)
            .addAction(0, "Turn off", stopPending)
            .build()
    }

    fun isLockedOrScreenOff(context: Context): Boolean {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val km = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        return (pm?.isInteractive == false) || (km?.isKeyguardLocked == true)
    }

    fun showDangerAlert(
        context: Context,
        type: String,
        title: String,
        subtitle: String,
        rawLabel: String,
        confidence: Double,
        timestampMs: Long,
        persistHistory: Boolean = true,
    ) {
        ensureChannels(context)
        if (persistHistory) {
            appendHistory(context, type, rawLabel, confidence, timestampMs)
        }

        val payload = mapOf(
            "type" to type,
            "raw_label" to rawLabel,
            "confidence" to confidence,
            "timestamp_ms" to timestampMs,
            "from_lock_or_bg" to (!MainActivity.isResumed || isLockedOrScreenOff(context)),
        )
        val deliveredLive = DangerMonitorService.emitLiveAlert(payload)

        val lockedOrOff = isLockedOrScreenOff(context)
        val appVisibleAndUnlocked = MainActivity.isResumed && !lockedOrOff && deliveredLive

        val matchLabel = if (confidence >= 0.60) "Strong match" else "Possible match"
        val notifTitle = "Danger Sound: $title"
        val notifBody = "$rawLabel · $matchLabel · $subtitle. Check your surroundings."

        val openIntent = Intent(context, MainActivity::class.java).apply {
            action = "com.example.lafzio.OPEN_DANGER_$timestampMs"
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_ACTION, ACTION_OPEN)
            putExtra(EXTRA_TYPE, type)
            putExtra(EXTRA_RAW_LABEL, rawLabel)
            putExtra(EXTRA_CONFIDENCE, confidence)
            putExtra(EXTRA_TIMESTAMP_MS, timestampMs)
        }
        val openPendingIntent = PendingIntent.getActivity(
            context,
            303,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val dismissIntent = Intent(context, DangerAlertActionReceiver::class.java).apply {
            action = ACTION_DISMISS_ALERT
        }
        val dismissPendingIntent = PendingIntent.getBroadcast(
            context,
            304,
            dismissIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        if (!appVisibleAndUnlocked) {
            triggerUrgentVibration(context)
        }

        if (lockedOrOff) {
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            if (pm != null) {
                try {
                    @Suppress("DEPRECATION")
                    val wl = pm.newWakeLock(
                        PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                            PowerManager.ACQUIRE_CAUSES_WAKEUP or
                            PowerManager.ON_AFTER_RELEASE,
                        "lafzio:danger_alert_wake",
                    )
                    wl.acquire(10_000L)
                } catch (_: Exception) {}
            }
        }

        val builder = NotificationCompat.Builder(context, ALERT_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(notifTitle)
            .setContentText(notifBody)
            .setStyle(NotificationCompat.BigTextStyle().bigText(notifBody))
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(openPendingIntent)
            .addAction(0, "Dismiss", dismissPendingIntent)

        if (!appVisibleAndUnlocked) {
            builder.setFullScreenIntent(openPendingIntent, true)
        }

        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        mgr.notify(NOTIF_ID_ALERT, builder.build())

        if (lockedOrOff) {
            try {
                context.startActivity(openIntent)
            } catch (_: Exception) {}
        }
    }

    fun cancelAlertNotification(context: Context) {
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        mgr.cancel(NOTIF_ID_ALERT)
    }

    fun setFlutterBgEnabled(context: Context, enabled: Boolean) {
        context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_FLUTTER_BG_ENABLED, enabled)
            .apply()
    }

    fun appendHistory(
        context: Context,
        type: String,
        rawLabel: String,
        confidence: Double,
        timestampMs: Long,
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_HISTORY, "[]") ?: "[]"
        val current = try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
        val next = JSONArray()
        next.put(
            JSONObject().apply {
                put("type", type)
                put("raw_label", rawLabel)
                put("confidence", confidence)
                put("timestamp_ms", timestampMs)
            },
        )
        val limit = minOf(current.length(), 24)
        for (i in 0 until limit) {
            val obj = current.optJSONObject(i) ?: continue
            // Avoid duplicate entry for the same timestamp and type
            if (obj.optLong("timestamp_ms") == timestampMs && obj.optString("type") == type) {
                continue
            }
            next.put(obj)
        }
        prefs.edit().putString(KEY_HISTORY, next.toString()).apply()
    }

    fun getHistoryList(context: Context): List<Map<String, Any>> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_HISTORY, "[]") ?: "[]"
        val arr = try {
            JSONArray(raw)
        } catch (_: Exception) {
            return emptyList()
        }
        val list = ArrayList<Map<String, Any>>(arr.length())
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            list.add(
                mapOf(
                    "type" to obj.optString("type", "siren"),
                    "raw_label" to obj.optString("raw_label", "Hazard"),
                    "confidence" to obj.optDouble("confidence", 0.0),
                    "timestamp_ms" to obj.optLong("timestamp_ms", 0L),
                ),
            )
        }
        return list
    }

    private fun triggerUrgentVibration(context: Context) {
        val pattern = longArrayOf(0, 450, 150, 450, 150, 650)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vm?.defaultVibrator?.vibrate(VibrationEffect.createWaveform(pattern, -1))
            } else {
                @Suppress("DEPRECATION")
                val v = context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    v?.vibrate(VibrationEffect.createWaveform(pattern, -1))
                } else {
                    @Suppress("DEPRECATION")
                    v?.vibrate(pattern, -1)
                }
            }
        } catch (_: Exception) {}
    }
}
