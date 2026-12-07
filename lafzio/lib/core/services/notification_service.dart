import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Delivers instant Android notifications for danger alerts, incoming calls, and messages.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const int _incomingCallNotifId = 1001;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const settings = InitializationSettings(android: androidInit);
      await _plugin.initialize(settings);
      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService init error: $e');
    }
  }

  Future<void> showDangerAlert({
    required String title,
    required String body,
  }) async {
    try {
      await init();
      const androidDetails = AndroidNotificationDetails(
        'lafzio_danger_alerts',
        'Danger Sound Alerts',
        channelDescription:
            'Immediate alerts when hazardous surrounding sounds are detected.',
        importance: Importance.max,
        priority: Priority.max,
        enableVibration: true,
        fullScreenIntent: true,
      );
      await _plugin.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        const NotificationDetails(android: androidDetails),
      );
    } catch (e) {
      debugPrint('NotificationService showDangerAlert error: $e');
    }
  }

  Future<void> showMessageNotification({
    required String senderName,
    required String body,
  }) async {
    try {
      await init();
      const androidDetails = AndroidNotificationDetails(
        'lafzio_messages_v1',
        'Messages',
        channelDescription: 'New incoming chat message alerts.',
        importance: Importance.high,
        priority: Priority.high,
        sound: RawResourceAndroidNotificationSound('msg_tone'),
        enableVibration: true,
      );
      await _plugin.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        senderName,
        body,
        const NotificationDetails(android: androidDetails),
      );
    } catch (e) {
      debugPrint('NotificationService showMessageNotification error: $e');
    }
  }

  Future<void> showIncomingCall({required String callerName}) async {
    try {
      await init();
      const androidDetails = AndroidNotificationDetails(
        'lafzio_incoming_calls_v2',
        'Incoming Video Calls',
        channelDescription:
            'Visual and ringtone alerts for incoming Lafzio video calls.',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.call,
        playSound: false,
        enableVibration: true,
        fullScreenIntent: true,
        ongoing: true,
        autoCancel: true,
      );
      await _plugin.show(
        _incomingCallNotifId,
        'Incoming Video Call',
        '$callerName is calling on Lafzio — tap to answer',
        const NotificationDetails(android: androidDetails),
      );
    } catch (e) {
      debugPrint('NotificationService showIncomingCall error: $e');
    }
  }

  Future<void> cancelIncomingCall() async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(_incomingCallNotifId);
    } catch (e) {
      debugPrint('NotificationService cancelIncomingCall error: $e');
    }
  }
}
