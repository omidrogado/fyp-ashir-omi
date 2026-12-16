package com.example.lafzio

import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Shader
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.Looper
import android.os.PowerManager
import android.util.Base64
import androidx.core.app.NotificationCompat
import androidx.core.app.Person
import androidx.core.graphics.drawable.IconCompat
import org.json.JSONArray
import java.net.HttpURLConnection
import java.net.URL

object IncomingCallNotifier {
    const val CHANNEL_ID = "lafzio_calls_callstyle_v1"
    const val MISSED_CHANNEL_ID = "lafzio_missed_calls_v1"
    const val NOTIF_ID = 2001

    const val EXTRA_ACTION = "lafzio_call_action"
    const val EXTRA_CALL_ID = "lafzio_call_id"
    const val EXTRA_CALLER_ID = "lafzio_caller_id"
    const val EXTRA_CALLER_NAME = "lafzio_caller_name"

    const val ACTION_OPEN = "open"
    const val ACTION_ANSWER = "answer"
    const val ACTION_OPEN_CALLS = "open_calls"
    const val ACTION_DECLINE = "com.example.lafzio.ACTION_DECLINE_CALL"

    private const val PREFS_NAME = "lafzio_call_prefs"
    private const val KEY_SUPA_URL = "supa_url"
    private const val KEY_SUPA_KEY = "supa_key"
    private const val KEY_JWT = "supa_jwt"
    private const val KEY_REFRESH = "supa_refresh"
    private const val KEY_ACTIVE_CALL_ID = "active_ringing_call_id"
    private const val KEY_ACTIVE_CALLER_ID = "active_ringing_caller_id"
    private const val KEY_ACTIVE_CALLER_NAME = "active_ringing_caller_name"
    private const val KEY_LAST_MISSED_CALL_ID = "last_missed_call_id"

    fun canUseFullScreenIntent(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < 34) return true
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return true
        return mgr.canUseFullScreenIntent()
    }

    fun showIncomingCall(
        context: Context,
        callId: String,
        callerId: String,
        callerName: String,
        callerAvatarUrl: String? = null,
    ) {
        ensureChannel(context)
        val safeName = callerName.trim().ifEmpty { "Lafzio User" }

        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ACTIVE_CALL_ID, callId)
            .putString(KEY_ACTIVE_CALLER_ID, callerId)
            .putString(KEY_ACTIVE_CALLER_NAME, safeName)
            .apply()

        val openIntent = Intent(context, MainActivity::class.java).apply {
            action = "com.example.lafzio.OPEN_CALL_$callId"
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_ACTION, ACTION_OPEN)
            putExtra(EXTRA_CALL_ID, callId)
            putExtra(EXTRA_CALLER_ID, callerId)
            putExtra(EXTRA_CALLER_NAME, safeName)
        }
        val openPendingIntent = PendingIntent.getActivity(
            context,
            201,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val answerIntent = Intent(context, MainActivity::class.java).apply {
            action = "com.example.lafzio.ANSWER_CALL_$callId"
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_ACTION, ACTION_ANSWER)
            putExtra(EXTRA_CALL_ID, callId)
            putExtra(EXTRA_CALLER_ID, callerId)
            putExtra(EXTRA_CALLER_NAME, safeName)
        }
        val answerPendingIntent = PendingIntent.getActivity(
            context,
            202,
            answerIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val declineIntent = Intent(context, IncomingCallActionReceiver::class.java).apply {
            action = ACTION_DECLINE
            putExtra(EXTRA_CALL_ID, callId)
        }
        val declinePendingIntent = PendingIntent.getBroadcast(
            context,
            203,
            declineIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val avatarBitmap = resolveCallerAvatarBitmap(context, callerId, callerAvatarUrl)

        val personBuilder = Person.Builder()
            .setName(safeName)
            .setImportant(true)
        if (avatarBitmap != null) {
            personBuilder.setIcon(IconCompat.createWithBitmap(avatarBitmap))
        }
        val caller = personBuilder.build()

        val callStyle = NotificationCompat.CallStyle.forIncomingCall(
            caller,
            declinePendingIntent,
            answerPendingIntent,
        )

        val notifBuilder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_call_notif)
            .setContentTitle(safeName)
            .setContentText("Incoming video call")
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(openPendingIntent)
            .setFullScreenIntent(openPendingIntent, true)
            .setStyle(callStyle)
        if (avatarBitmap != null) {
            notifBuilder.setLargeIcon(avatarBitmap)
        }
        val notification = notifBuilder.build()

        notification.flags = notification.flags or Notification.FLAG_INSISTENT or Notification.FLAG_NO_CLEAR

        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val km = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        val isLockedOrScreenOff = (pm?.isInteractive == false) || (km?.isKeyguardLocked == true)

        if (pm != null && isLockedOrScreenOff) {
            try {
                @Suppress("DEPRECATION")
                val wl = pm.newWakeLock(
                    PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                        PowerManager.ACQUIRE_CAUSES_WAKEUP or
                        PowerManager.ON_AFTER_RELEASE,
                    "lafzio:incoming_call_wake",
                )
                wl.acquire(10_000L)
            } catch (_: Exception) {}
        }

        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        mgr.notify(NOTIF_ID, notification)

        // When locked or screen off, attempt direct activity wake if OS delays or blocks fullScreenIntent
        if (isLockedOrScreenOff) {
            try {
                context.startActivity(openIntent)
            } catch (_: Exception) {}
        }
    }

    fun cancel(context: Context, callId: String? = null) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (callId != null && callId.isNotEmpty()) {
            val active = prefs.getString(KEY_ACTIVE_CALL_ID, null)
            if (active != null && active != callId) {
                return
            }
        }
        prefs.edit()
            .remove(KEY_ACTIVE_CALL_ID)
            .remove(KEY_ACTIVE_CALLER_ID)
            .remove(KEY_ACTIVE_CALLER_NAME)
            .apply()
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        mgr.cancel(NOTIF_ID)
    }

    fun handleRemoteCallEnded(
        context: Context,
        callId: String?,
        callerIdHint: String? = null,
        callerNameHint: String? = null,
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val activeId = prefs.getString(KEY_ACTIVE_CALL_ID, null)
        val storedCallerId = prefs.getString(KEY_ACTIVE_CALLER_ID, null)
        val storedCallerName = prefs.getString(KEY_ACTIVE_CALLER_NAME, null)
        val wasRingingThisCall = !callId.isNullOrEmpty() && activeId == callId

        cancel(context, callId)

        if (wasRingingThisCall) {
            val resolvedCallerId = callerIdHint?.takeIf { it.isNotEmpty() } ?: storedCallerId.orEmpty()
            val resolvedCallerName = callerNameHint?.takeIf { it.isNotEmpty() } ?: storedCallerName ?: "Lafzio User"
            showMissedCall(
                context = context,
                callId = callId!!,
                callerId = resolvedCallerId,
                callerName = resolvedCallerName,
            )
        }
    }

    fun showMissedCall(
        context: Context,
        callId: String,
        callerId: String,
        callerName: String,
        callerAvatarUrl: String? = null,
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (callId.isNotEmpty() && prefs.getString(KEY_LAST_MISSED_CALL_ID, null) == callId) {
            return
        }
        if (callId.isNotEmpty()) {
            prefs.edit().putString(KEY_LAST_MISSED_CALL_ID, callId).apply()
        }

        ensureMissedChannel(context)
        val safeName = callerName.trim().ifEmpty { "Lafzio User" }
        val avatarBitmap = resolveCallerAvatarBitmap(context, callerId, callerAvatarUrl)

        val openIntent = Intent(context, MainActivity::class.java).apply {
            action = "com.example.lafzio.MISSED_CALL_$callId"
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_ACTION, ACTION_OPEN_CALLS)
            putExtra(EXTRA_CALL_ID, callId)
            putExtra(EXTRA_CALLER_ID, callerId)
            putExtra(EXTRA_CALLER_NAME, safeName)
        }
        val reqCode = 400 + (callId.hashCode() and 0x0FFF)
        val openPending = PendingIntent.getActivity(
            context,
            reqCode,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = NotificationCompat.Builder(context, MISSED_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_call_notif)
            .setColor(0xFFE5342A.toInt())
            .setContentTitle("Missed video call")
            .setContentText(safeName)
            .setCategory(NotificationCompat.CATEGORY_MISSED_CALL)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(openPending)
        if (avatarBitmap != null) {
            builder.setLargeIcon(avatarBitmap)
        }

        val notifId = 2100 + (callId.hashCode() and 0x0FFF)
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        mgr.notify(notifId, builder.build())
    }

    private fun ensureMissedChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (mgr.getNotificationChannel(MISSED_CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            MISSED_CHANNEL_ID,
            "Missed Calls",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Notifications when an incoming video call is missed."
            enableVibration(true)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        mgr.createNotificationChannel(channel)
    }

    fun saveAuthContext(
        context: Context,
        url: String,
        anonKey: String,
        jwt: String,
        refreshToken: String,
    ) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SUPA_URL, url)
            .putString(KEY_SUPA_KEY, anonKey)
            .putString(KEY_JWT, jwt)
            .putString(KEY_REFRESH, refreshToken)
            .apply()
    }

    fun clearAuthContext(context: Context) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove(KEY_JWT)
            .remove(KEY_REFRESH)
            .remove(KEY_ACTIVE_CALL_ID)
            .apply()
    }

    fun getAuthContext(context: Context): AuthContext? {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val url = prefs.getString(KEY_SUPA_URL, null) ?: return null
        val key = prefs.getString(KEY_SUPA_KEY, null) ?: return null
        val jwt = prefs.getString(KEY_JWT, null) ?: return null
        val refresh = prefs.getString(KEY_REFRESH, null) ?: ""
        return AuthContext(url, key, jwt, refresh)
    }

    fun isAppInForeground(context: Context): Boolean {
        return MainActivity.isResumed && !DangerAlertNotifier.isLockedOrScreenOff(context)
    }

    fun resolveCallerAvatarBitmap(
        context: Context,
        callerId: String,
        avatarUrlHint: String? = null,
    ): Bitmap? {
        var rawUrl = avatarUrlHint?.trim()?.takeIf { it.isNotEmpty() }
        if (rawUrl == null && callerId.isNotEmpty()) {
            rawUrl = lookupLocalAvatarUrl(context, callerId)
        }
        if (rawUrl == null && callerId.isNotEmpty() && Looper.myLooper() != Looper.getMainLooper()) {
            rawUrl = fetchRemoteAvatarUrl(context, callerId)
        }
        if (rawUrl.isNullOrEmpty()) return null
        val decoded = decodeBitmapFromUrlOrData(rawUrl) ?: return null
        val circular = toCircularBitmap(decoded, 192)
        if (circular !== decoded) decoded.recycle()
        return circular
    }

    private fun lookupLocalAvatarUrl(context: Context, callerId: String): String? {
        val dbFile = context.getDatabasePath("lafzio_local.db")
        if (!dbFile.exists()) return null
        return try {
            SQLiteDatabase.openDatabase(
                dbFile.path,
                null,
                SQLiteDatabase.OPEN_READONLY,
            ).use { db ->
                db.rawQuery(
                    "SELECT peer_avatar_url FROM chats WHERE peer_id = ? AND peer_avatar_url IS NOT NULL AND peer_avatar_url != '' LIMIT 1",
                    arrayOf(callerId),
                ).use { cursor ->
                    if (cursor.moveToFirst()) cursor.getString(0) else null
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun fetchRemoteAvatarUrl(context: Context, callerId: String): String? {
        val auth = getAuthContext(context) ?: return null
        return try {
            val endpoint = "${auth.url.trimEnd('/')}/rest/v1/profiles?id=eq.${Uri.encode(callerId)}&select=avatar_url&limit=1"
            val conn = (URL(endpoint).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 2000
                readTimeout = 2000
                setRequestProperty("apikey", auth.anonKey)
                setRequestProperty("Authorization", "Bearer ${auth.jwt}")
            }
            if (conn.responseCode !in 200..299) {
                conn.disconnect()
                return null
            }
            val body = conn.inputStream.bufferedReader().use { it.readText() }
            conn.disconnect()
            val arr = JSONArray(body)
            if (arr.length() == 0) return null
            arr.optJSONObject(0)?.optString("avatar_url")?.takeIf { it.isNotEmpty() }
        } catch (_: Exception) {
            null
        }
    }

    private fun decodeBitmapFromUrlOrData(rawUrl: String): Bitmap? {
        return try {
            if (rawUrl.startsWith("data:image/")) {
                val comma = rawUrl.indexOf(',')
                if (comma < 0) return null
                val bytes = Base64.decode(rawUrl.substring(comma + 1), Base64.DEFAULT)
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            } else if ((rawUrl.startsWith("http://") || rawUrl.startsWith("https://")) &&
                Looper.myLooper() != Looper.getMainLooper()
            ) {
                val conn = (URL(rawUrl).openConnection() as HttpURLConnection).apply {
                    connectTimeout = 2000
                    readTimeout = 2000
                }
                if (conn.responseCode !in 200..299) {
                    conn.disconnect()
                    return null
                }
                val bytes = conn.inputStream.use { it.readBytes() }
                conn.disconnect()
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            } else {
                null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun toCircularBitmap(source: Bitmap, sizePx: Int): Bitmap {
        val minDim = minOf(source.width, source.height).coerceAtLeast(1)
        val x = (source.width - minDim) / 2
        val y = (source.height - minDim) / 2
        val square = Bitmap.createBitmap(source, x, y, minDim, minDim)
        val scaled = if (minDim != sizePx) {
            Bitmap.createScaledBitmap(square, sizePx, sizePx, true).also {
                if (it !== square) square.recycle()
            }
        } else {
            square
        }

        val output = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = BitmapShader(scaled, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
        }
        val radius = sizePx / 2f
        canvas.drawCircle(radius, radius, radius, paint)
        if (scaled !== output && scaled !== source) scaled.recycle()
        return output
    }

    private fun ensureChannel(context: Context) {
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (mgr.getNotificationChannel(CHANNEL_ID) != null) return
        val soundUri = Uri.parse("android.resource://${context.packageName}/${R.raw.call_ringtone}")
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Incoming Video Calls",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "WhatsApp-style ringing notifications with Answer and Decline actions."
            setSound(soundUri, attrs)
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 600, 400, 600)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        mgr.createNotificationChannel(channel)
    }

    data class AuthContext(
        val url: String,
        val anonKey: String,
        val jwt: String,
        val refreshToken: String,
    )
}
