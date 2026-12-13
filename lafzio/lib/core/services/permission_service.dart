import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'push_service.dart';

/// Handles runtime permissions for camera, microphone, notifications, and calls.
class PermissionService {
  static bool get _isMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<bool> _safeCheck(Future<bool> Function() fn) async {
    if (!_isMobilePlatform) return false;
    try {
      return await fn().timeout(
        const Duration(seconds: 2),
        onTimeout: () => false,
      );
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _safeRequest(Permission permission) async {
    if (!_isMobilePlatform) return false;
    try {
      return (await permission.request()).isGranted;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  // Static helpers used by PermissionsScreen and post-login checks
  static Future<bool> isCameraGranted() =>
      _safeCheck(() => Permission.camera.isGranted);
  static Future<bool> isMicGranted() =>
      _safeCheck(() => Permission.microphone.isGranted);
  static Future<bool> isNotificationGranted() =>
      _safeCheck(() => Permission.notification.isGranted);
  static Future<bool> isBatteryOptimizationIgnored() =>
      _safeCheck(() => Permission.ignoreBatteryOptimizations.isGranted);
  static Future<bool> isFullScreenCallAllowed() async {
    if (!_isMobilePlatform) return true;
    return PushService.instance.canUseFullScreenIntent().timeout(
          const Duration(seconds: 2),
          onTimeout: () => true,
        );
  }

  static Future<bool> requestCamera() => _safeRequest(Permission.camera);
  static Future<bool> requestMic() => _safeRequest(Permission.microphone);
  static Future<bool> requestNotifications() =>
      _safeRequest(Permission.notification);
  static Future<bool> requestIgnoreBatteryOptimization() =>
      _safeRequest(Permission.ignoreBatteryOptimizations);
  static Future<void> openFullScreenCallSettings() =>
      PushService.instance.openFullScreenIntentSettings();
  static Future<bool> openSystemAppSettings() =>
      _safeCheck(openAppSettings);

  /// Returns true when all chat, call, notification, and background wake
  /// permissions needed for reliable incoming calls are already granted.
  static Future<bool> areAllCorePermissionsGranted() async {
    final results = await Future.wait([
      isCameraGranted(),
      isMicGranted(),
      isNotificationGranted(),
      isFullScreenCallAllowed(),
      isBatteryOptimizationIgnored(),
    ]);
    return results.every((granted) => granted);
  }

  // Instance methods used by DangerAlertService
  Future<bool> hasMicrophonePermission() async {
    final status = await Permission.microphone.status;
    return status.isGranted;
  }

  Future<bool> requestMicrophonePermission() async {
    final current = await Permission.microphone.status;
    if (current.isGranted) {
      return true;
    }
    final result = await Permission.microphone.request();
    return result.isGranted;
  }

  Future<bool> isMicrophonePermanentlyDenied() async {
    final status = await Permission.microphone.status;
    return status.isPermanentlyDenied;
  }

  Future<bool> openSettings() {
    return openAppSettings();
  }
}
