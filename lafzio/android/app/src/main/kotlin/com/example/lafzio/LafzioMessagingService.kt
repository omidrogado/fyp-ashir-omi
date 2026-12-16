package com.example.lafzio

import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService

/**
 * Intercepts incoming `call` and `call_ended` FCM pushes directly in Kotlin
 * so WhatsApp-style `CallStyle` notifications appear in <50ms even when the app is closed.
 */
class LafzioMessagingService : FlutterFirebaseMessagingService() {
    override fun onMessageReceived(remoteMessage: RemoteMessage) {
        val data = remoteMessage.data
        val type = data["type"] ?: ""

        if (type == "call") {
            val sentAtMs = data["sent_at"]?.toLongOrNull()
            if (sentAtMs != null && System.currentTimeMillis() - sentAtMs > 70_000L) {
                return
            }
            if (!IncomingCallNotifier.isAppInForeground(this)) {
                val callId = data["call_id"] ?: ""
                if (callId.isNotEmpty()) {
                    val callerId = data["caller_id"] ?: ""
                    val callerName = data["caller_name"] ?: data["sender_name"] ?: "Lafzio User"
                    val callerAvatarUrl = data["caller_avatar_url"]
                    IncomingCallNotifier.showIncomingCall(
                        context = this,
                        callId = callId,
                        callerId = callerId,
                        callerName = callerName,
                        callerAvatarUrl = callerAvatarUrl,
                    )
                }
            }
            return
        }

        if (type == "call_ended") {
            val callId = data["call_id"]
            val callerId = data["caller_id"]
            val callerName = data["caller_name"] ?: data["sender_name"]
            IncomingCallNotifier.handleRemoteCallEnded(this, callId, callerId, callerName)
            return
        }

        super.onMessageReceived(remoteMessage)
    }
}
