import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Delivers instant Android notifications for danger alerts, incoming calls, and messages.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const int _incomingCallNotifId = 1001;
  static const _nativeCallChannel = MethodChannel('com.lafzio.calls');

  final _plugin = FlutterLocalNotificationsPlugin();
  final _tapController = StreamController<Map<String, dynamic>>.broadcast();
  bool _initialized = false;
  Map<String, dynamic>? _launchPayload;

  Stream<Map<String, dynamic>> get notificationTaps => _tapController.stream;

  Map<String, dynamic>? consumeLaunchPayload() {
    final p = _launchPayload;
    _launchPayload = null;
    return p;
  }

  Map<String, dynamic>? _decodePayload(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const settings = InitializationSettings(android: androidInit);
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (response) {
          final parsed = _decodePayload(response.payload);
          if (parsed != null) _tapController.add(parsed);
        },
      );
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        _launchPayload = _decodePayload(details?.notificationResponse?.payload);
      }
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
    String? chatId,
    String? messageId,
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
      final notifId = messageId != null && messageId.isNotEmpty
          ? (messageId.hashCode & 0x7fffffff)
          : DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await _plugin.show(
        notifId,
        senderName,
        body,
        const NotificationDetails(android: androidDetails),
        payload: chatId != null
            ? jsonEncode({'type': 'message', 'chat_id': chatId})
            : null,
      );
    } catch (e) {
      debugPrint('NotificationService showMessageNotification error: $e');
    }
  }

  AndroidBitmap<Object>? _largeIconFromAvatarUrl(String? avatarUrl) {
    final url = avatarUrl?.trim();
    if (url == null || !url.startsWith('data:image/')) return null;
    final comma = url.indexOf(',');
    if (comma < 0) return null;
    try {
      return ByteArrayAndroidBitmap(base64Decode(url.substring(comma + 1)));
    } catch (_) {
      return null;
    }
  }

  Future<void> showIncomingCall({
    required String callerName,
    bool withRingtone = false,
    String? callId,
    String? avatarUrl,
  }) async {
    try {
      await init();
      final largeIcon = _largeIconFromAvatarUrl(avatarUrl);
      final androidDetails = withRingtone
          ? AndroidNotificationDetails(
              'lafzio_incoming_calls_push_v1',
              'Incoming Video Calls (Ringtone)',
              channelDescription:
                  'Full-screen ringing alerts when the app is minimized or closed.',
              importance: Importance.max,
              priority: Priority.max,
              category: AndroidNotificationCategory.call,
              largeIcon: largeIcon,
              sound: const RawResourceAndroidNotificationSound('call_ringtone'),
              playSound: true,
              enableVibration: true,
              fullScreenIntent: true,
              ongoing: true,
              autoCancel: true,
              additionalFlags: Int32List.fromList([4]), // FLAG_INSISTENT loop
            )
          : AndroidNotificationDetails(
              'lafzio_incoming_calls_v2',
              'Incoming Video Calls',
              channelDescription:
                  'Visual and ringtone alerts for incoming Lafzio video calls.',
              importance: Importance.max,
              priority: Priority.max,
              category: AndroidNotificationCategory.call,
              largeIcon: largeIcon,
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
        NotificationDetails(android: androidDetails),
        payload: callId != null
            ? jsonEncode({'type': 'call', 'call_id': callId})
            : null,
      );
    } catch (e) {
      debugPrint('NotificationService showIncomingCall error: $e');
    }
  }

  Future<void> cancelIncomingCall({String? callId}) async {
    try {
      await _nativeCallChannel.invokeMethod<void>(
        'cancelIncomingCall',
        {'call_id': callId},
      );
    } on MissingPluginException {
      // Ignored in unit tests / background isolate
    } catch (_) {}
    try {
      await init();
      await _plugin.cancel(_incomingCallNotifId);
    } catch (e) {
      debugPrint('NotificationService cancelIncomingCall error: $e');
    }
  }

  Future<void> showMissedCall({
    required String callerName,
    String? callerId,
    String? callId,
    String? avatarUrl,
  }) async {
    try {
      await _nativeCallChannel.invokeMethod<void>('showMissedCall', {
        'call_id': callId ?? '',
        'caller_id': callerId ?? '',
        'caller_name': callerName,
        'avatar_url': avatarUrl,
      });
      return;
    } on MissingPluginException {
      // Fallback below for unit tests / non-Android hosts
    } catch (_) {}

    try {
      await init();
      final largeIcon = _largeIconFromAvatarUrl(avatarUrl);
      final androidDetails = AndroidNotificationDetails(
        'lafzio_missed_calls_v1',
        'Missed Calls',
        channelDescription: 'Notifications when an incoming video call is missed.',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.missedCall,
        color: const Color(0xFFE5342A),
        largeIcon: largeIcon,
      );
      final notifId = 2100 + ((callId ?? callerName).hashCode & 0x0FFF);
      await _plugin.show(
        notifId,
        'Missed video call',
        callerName,
        NotificationDetails(android: androidDetails),
        payload: jsonEncode({'type': 'missed_call', 'call_id': callId ?? ''}),
      );
    } catch (e) {
      debugPrint('NotificationService showMissedCall error: $e');
    }
  }
}
