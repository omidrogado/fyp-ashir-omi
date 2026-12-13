package com.example.lafzio

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

/**
 * Handles tapping the red "Decline" action right inside the Android call notification
 * without opening the app UI, updating Supabase `calls.status = 'declined'` directly.
 */
class IncomingCallActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != IncomingCallNotifier.ACTION_DECLINE) return
        val callId = intent.getStringExtra(IncomingCallNotifier.EXTRA_CALL_ID) ?: ""
        IncomingCallNotifier.cancel(context, callId)
        if (callId.isEmpty()) return

        val pending = goAsync()
        Thread {
            try {
                declineCallInSupabase(context, callId)
            } catch (_: Exception) {
            } finally {
                pending.finish()
            }
        }.start()
    }

    private fun declineCallInSupabase(context: Context, callId: String) {
        val auth = IncomingCallNotifier.getAuthContext(context) ?: return
        var jwt = auth.jwt
        var status = patchCallDeclined(auth.url, auth.anonKey, jwt, callId)
        if (status == 401 && auth.refreshToken.isNotEmpty()) {
            val refreshed = refreshJwt(auth.url, auth.anonKey, auth.refreshToken)
            if (refreshed != null) {
                IncomingCallNotifier.saveAuthContext(
                    context,
                    auth.url,
                    auth.anonKey,
                    refreshed.first,
                    refreshed.second,
                )
                jwt = refreshed.first
                patchCallDeclined(auth.url, auth.anonKey, jwt, callId)
            }
        }
    }

    private fun patchCallDeclined(
        baseUrl: String,
        anonKey: String,
        jwt: String,
        callId: String,
    ): Int {
        val encodedId = URLEncoder.encode(callId, "UTF-8")
        val conn = (URL("$baseUrl/rest/v1/calls?id=eq.$encodedId").openConnection() as HttpURLConnection).apply {
            requestMethod = "PATCH"
            connectTimeout = 8000
            readTimeout = 8000
            doOutput = true
            setRequestProperty("apikey", anonKey)
            setRequestProperty("Authorization", "Bearer $jwt")
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("Prefer", "return=minimal")
        }
        conn.outputStream.use { it.write("""{"status":"declined"}""".toByteArray()) }
        val code = conn.responseCode
        conn.disconnect()
        return code
    }

    private fun refreshJwt(
        baseUrl: String,
        anonKey: String,
        refreshToken: String,
    ): Pair<String, String>? {
        val conn = (URL("$baseUrl/auth/v1/token?grant_type=refresh_token").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 8000
            readTimeout = 8000
            doOutput = true
            setRequestProperty("apikey", anonKey)
            setRequestProperty("Content-Type", "application/json")
        }
        val body = JSONObject().put("refresh_token", refreshToken).toString()
        conn.outputStream.use { it.write(body.toByteArray()) }
        if (conn.responseCode !in 200..299) {
            conn.disconnect()
            return null
        }
        val text = conn.inputStream.bufferedReader().readText()
        conn.disconnect()
        val json = JSONObject(text)
        val nextJwt = json.optString("access_token", "")
        val nextRefresh = json.optString("refresh_token", refreshToken)
        return if (nextJwt.isNotEmpty()) Pair(nextJwt, nextRefresh) else null
    }
}
