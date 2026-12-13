import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../constants/app_constants.dart';
import 'notification_service.dart';
import 'supabase_service.dart';

class CallPushAction {
  const CallPushAction({
    required this.action,
    required this.callId,
    required this.callerId,
    required this.callerName,
  });

  final String action; // 'open' | 'answer'
  final String callId;
  final String callerId;
  final String callerName;

  factory CallPushAction.fromMap(Map<Object?, Object?> map) => CallPushAction(
        action: map['action']?.toString() ?? 'open',
        callId: map['call_id']?.toString() ?? '',
        callerId: map['caller_id']?.toString() ?? '',
        callerName: map['caller_name']?.toString() ?? 'Lafzio User',
      );
}

/// Headless FCM background handler invoked when app is minimized or closed.
/// `call` / `call_ended` pushes are handled natively in <50ms by `LafzioMessagingService`
/// using Android `CallStyle`; this isolate handles chat message notifications.
@pragma('vm:entry-point')
Future<void> lafzioBackgroundPushHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final data = message.data;
  final type = data['type']?.toString() ?? '';

  if (type != 'message') return;

  await NotificationService.instance.init();
  await NotificationService.instance.showMessageNotification(
    senderName: data['sender_name']?.toString() ?? 'Lafzio',
    body: data['body']?.toString() ?? 'New message',
    chatId: data['chat_id']?.toString(),
    messageId: data['message_id']?.toString(),
  );
}

/// Manages Firebase Cloud Messaging tokens and invokes Supabase `dynamic-api`.
/// Database and Auth remain on Supabase; FCM is used solely for push delivery.
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  static const _callChannel = MethodChannel('com.lafzio.calls');

  bool _ready = false;
  bool _hasPendingCallLaunch = false;
  String? _activeUserId;
  final _chatOpenController = StreamController<String>.broadcast();
  final _callActionController = StreamController<CallPushAction>.broadcast();
  String? _pendingLaunchChatId;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;

  bool get isReady => _ready;
  bool get hasPendingCallLaunch => _hasPendingCallLaunch;
  Stream<String> get chatNotificationTaps => _chatOpenController.stream;
  Stream<CallPushAction> get callNotificationActions =>
      _callActionController.stream;

  String? consumePendingLaunchChatId() {
    final id = _pendingLaunchChatId;
    _pendingLaunchChatId = null;
    return id;
  }

  Future<CallPushAction?> consumePendingCallAction() async {
    _hasPendingCallLaunch = false;
    try {
      final raw = await _callChannel
          .invokeMapMethod<Object?, Object?>('getPendingCallAction');
      if (raw == null) return null;
      final parsed = CallPushAction.fromMap(raw);
      return parsed.callId.isEmpty ? null : parsed;
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> setCallScreenActive(bool active) async {
    try {
      await _callChannel.invokeMethod<void>(
        'setCallScreenActive',
        {'active': active},
      );
    } on MissingPluginException {
      // Ignored in unit tests
    } catch (_) {}
  }

  Future<bool> canUseFullScreenIntent() async {
    try {
      return await _callChannel.invokeMethod<bool>('canUseFullScreenIntent') ??
          true;
    } on MissingPluginException {
      return true;
    } catch (_) {
      return true;
    }
  }

  Future<void> openFullScreenIntentSettings() async {
    try {
      await _callChannel.invokeMethod<void>('openFullScreenIntentSettings');
    } on MissingPluginException {
      // Ignored in unit tests
    } catch (_) {}
  }

  Future<void> init() async {
    _callChannel.setMethodCallHandler((call) async {
      if (call.method == 'onCallNotificationAction' && call.arguments is Map) {
        final parsed = CallPushAction.fromMap(
          call.arguments as Map<Object?, Object?>,
        );
        if (parsed.callId.isNotEmpty) {
          _callActionController.add(parsed);
        }
      }
    });
    try {
      _hasPendingCallLaunch =
          await _callChannel.invokeMethod<bool>('hasPendingCallAction') ??
              false;
    } on MissingPluginException {
      _hasPendingCallLaunch = false;
    } catch (_) {
      _hasPendingCallLaunch = false;
    }

    if (_ready) return;
    try {
      await Firebase.initializeApp();
      _ready = true;
      FirebaseMessaging.onBackgroundMessage(lafzioBackgroundPushHandler);

      // Keep getToken/onTokenRefresh for Android FCM HTTP v1 registration tokens
      // (onRegistered emits Firebase Installation ID instead of the FCM token).
      // ignore: deprecated_member_use
      _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen(
        (token) {
          final uid = _activeUserId;
          if (uid != null && token.isNotEmpty) {
            unawaited(_saveTokenToSupabase(uid, token));
          }
        },
      );

      _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        final chatId = msg.data['chat_id']?.toString();
        if (msg.data['type'] == 'message' &&
            chatId != null &&
            chatId.isNotEmpty) {
          _chatOpenController.add(chatId);
        }
      });

      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null &&
          initial.data['type'] == 'message' &&
          (initial.data['chat_id']?.toString().isNotEmpty ?? false)) {
        _pendingLaunchChatId = initial.data['chat_id']!.toString();
      }
    } catch (e) {
      // Safe fallback if google-services.json has not been bundled yet or in unit tests
      debugPrint('PushService init skipped: $e');
    }
  }

  Future<void> syncTokenForUser(String userId) async {
    _activeUserId = userId;
    await _syncNativeAuthContext();
    if (!_ready) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _saveTokenToSupabase(userId, token);
      }
    } catch (e) {
      debugPrint('PushService syncTokenForUser error: $e');
    }
  }

  Future<void> clearTokenForUser(String userId) async {
    if (_activeUserId == userId) {
      _activeUserId = null;
    }
    try {
      await _callChannel.invokeMethod<void>('clearAuthContext');
    } on MissingPluginException {
      // Ignored in unit tests
    } catch (_) {}
    if (!SupabaseService.isReady) return;
    try {
      await SupabaseService.client
          .from('profiles')
          .update({'fcm_token': null})
          .eq('id', userId);
    } catch (_) {
      // Ignore if offline or fcm_token column not migrated yet
    }
  }

  Future<void> _syncNativeAuthContext() async {
    if (!SupabaseService.isReady) return;
    final session = SupabaseService.client.auth.currentSession;
    if (session == null) return;
    try {
      await _callChannel.invokeMethod<void>('saveAuthContext', {
        'url': AppConstants.supabaseUrl,
        'anon_key': AppConstants.supabaseAnonKey,
        'jwt': session.accessToken,
        'refresh_token': session.refreshToken ?? '',
      });
    } on MissingPluginException {
      // Ignored in unit tests
    } catch (_) {}
  }

  Future<void> _saveTokenToSupabase(String userId, String token) async {
    if (!SupabaseService.isReady) return;
    try {
      await SupabaseService.client
          .from('profiles')
          .update({'fcm_token': token})
          .eq('id', userId);
    } catch (e) {
      debugPrint('PushService _saveTokenToSupabase error: $e');
    }
  }

  /// Sends a high-priority data-only FCM push via Supabase Edge Function `dynamic-api`.
  Future<void> sendPush({
    required String recipientId,
    required String type,
    Map<String, String> data = const {},
  }) async {
    if (!SupabaseService.isReady) return;
    try {
      final session = SupabaseService.client.auth.currentSession;
      if (session == null || session.isExpired) {
        try {
          await SupabaseService.client.auth.refreshSession();
          await _syncNativeAuthContext();
        } catch (_) {}
      }
      final res = await SupabaseService.client.functions.invoke(
        'dynamic-api',
        body: {
          'recipient_id': recipientId,
          'type': type,
          'sent_at': DateTime.now().millisecondsSinceEpoch.toString(),
          ...data,
        },
      );
      if (res.status >= 400) {
        debugPrint('PushService sendPush ($type) HTTP ${res.status}: ${res.data}');
      }
    } catch (e) {
      debugPrint('PushService sendPush ($type) skipped: $e');
    }
  }

  Future<void> dispose() async {
    await _tokenRefreshSub?.cancel();
    await _openedAppSub?.cancel();
    await _chatOpenController.close();
    await _callActionController.close();
  }
}
