import 'package:flutter/material.dart';
import 'app/app.dart';
import 'core/services/notification_service.dart';
import 'core/services/push_service.dart';
import 'core/services/supabase_service.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_repository.dart';
import 'features/danger_alerts/danger_alert_service.dart';
import 'features/danger_alerts/pcm_danger_detector.dart';

@pragma('vm:entry-point')
Future<void> dangerMonitorBackgroundMain() => runDangerMonitorBackground();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.init();
  await NotificationService.instance.init();
  await PushService.instance.init();

  final auth = AuthController(AuthRepository());
  await auth.restoreSession();

  final dangerService = DangerAlertService();
  await dangerService.init();

  runApp(
    LafzioApp(
      auth: auth,
      dangerService: dangerService,
      skipSplash:
          (auth.isLoggedIn && PushService.instance.hasPendingCallLaunch) ||
              dangerService.hasPendingAlertLaunch,
    ),
  );
}
