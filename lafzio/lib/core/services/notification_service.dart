import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Delivers instant Android notifications for danger sound alerts and incoming calls.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings);
    _initialized = true;
  }

  Future<void> showDangerAlert({
    required String title,
    required String body,
  }) async {
    await init();
    const androidDetails = AndroidNotificationDetails(
      'lafzio_danger_alerts',
      'Danger Sound Alerts',
      channelDescription: 'Immediate alerts when hazardous surrounding sounds are detected.',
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
  }
}
