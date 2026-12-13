package com.example.lafzio

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class DangerAlertActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        when (intent?.action) {
            DangerAlertNotifier.ACTION_TURN_OFF_MONITOR -> {
                DangerAlertNotifier.setFlutterBgEnabled(context, false)
                DangerMonitorService.emitBgStateChanged(false)
                context.stopService(Intent(context, DangerMonitorService::class.java))
            }
            DangerAlertNotifier.ACTION_DISMISS_ALERT -> {
                DangerAlertNotifier.cancelAlertNotification(context)
            }
        }
    }
}
