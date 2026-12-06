import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lafzio/app/app.dart';
import 'package:lafzio/core/constants/app_constants.dart';
import 'package:lafzio/core/theme/app_theme.dart';
import 'package:lafzio/features/auth/auth_controller.dart';
import 'package:lafzio/features/auth/auth_repository.dart';
import 'package:lafzio/features/danger_alerts/danger_alert_service.dart';
import 'package:lafzio/features/onboarding/screens/login_screen.dart';
import 'package:lafzio/ml/danger_sound_classifier.dart';
import 'package:lafzio/ml/stubs/fake_danger_classifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('phoneToAuthEmail normalizes Pakistani phone numbers', () {
    expect(
      AppConstants.phoneToAuthEmail('+92 300 1234567'),
      'u923001234567@lafzio.app',
    );
  });

  testWidgets('LafzioApp renders Get Started screen when logged out', (tester) async {
    final auth = AuthController(AuthRepository());
    final danger = DangerAlertService(
      classifier: FakeDangerClassifier(),
      onNotify: ({required title, required body}) async {},
    );

    await tester.pumpWidget(
      LafzioApp(
        auth: auth,
        dangerService: danger,
        skipSplash: true,
      ),
    );
    await tester.pump();

    expect(find.text('Lafzio'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
  });

  test('DangerAlertService records simulated hazards and triggers notify', () async {
    String? notifiedTitle;
    final service = DangerAlertService(
      classifier: FakeDangerClassifier(),
      onNotify: ({required title, required body}) async {
        notifiedTitle = title;
      },
    );

    service.simulateHazard(DangerType.siren);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(service.activeAlert?.type, DangerType.siren);
    expect(notifiedTitle, contains('Siren'));
    expect(service.history.length, 1);
    service.dispose();
  });

  testWidgets('Redesigned LoginScreen renders cleanly without overflow', (tester) async {
    final auth = AuthController(AuthRepository());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LoginScreen(
          auth: auth,
          onSuccess: () {},
          onCreateAccount: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('PK +92'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.textContaining('Create an account'), findsOneWidget);
  });
}
