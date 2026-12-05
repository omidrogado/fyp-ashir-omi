import 'package:permission_handler/permission_handler.dart';

/// Handles runtime permissions for camera, microphone, and notifications.
class PermissionService {
  // Static helpers used by Onboarding PermissionsScreen
  static Future<bool> isCameraGranted() => Permission.camera.isGranted;
  static Future<bool> isMicGranted() => Permission.microphone.isGranted;
  static Future<bool> isNotificationGranted() =>
      Permission.notification.isGranted;

  static Future<bool> requestCamera() async =>
      (await Permission.camera.request()).isGranted;

  static Future<bool> requestMic() async =>
      (await Permission.microphone.request()).isGranted;

  static Future<bool> requestNotifications() async =>
      (await Permission.notification.request()).isGranted;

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
