import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/local_db_service.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/auth_controller.dart';
import '../features/call/call_service.dart';
import '../features/danger_alerts/danger_alert_banner.dart';
import '../features/danger_alerts/danger_alert_service.dart';
import '../features/onboarding/screens/get_started_screen.dart';
import '../features/onboarding/screens/login_screen.dart';
import '../features/onboarding/screens/permissions_screen.dart';
import '../features/onboarding/screens/phone_screen.dart';
import '../features/onboarding/screens/profile_screen.dart';
import '../features/onboarding/screens/role_screen.dart';
import '../features/onboarding/screens/theme_screen.dart';
import '../features/splash/splash_screen.dart';
import 'app_shell.dart';

class LafzioApp extends StatefulWidget {
  const LafzioApp({
    super.key,
    required this.auth,
    required this.dangerService,
    this.skipSplash = false,
  });

  final AuthController auth;
  final DangerAlertService dangerService;
  final bool skipSplash;

  @override
  State<LafzioApp> createState() => _LafzioAppState();
}

class _LafzioAppState extends State<LafzioApp> {
  static const _kThemeMode = 'app_theme_mode';

  final _navKey = GlobalKey<NavigatorState>();
  late final CallService _callService = CallService(LocalDbService.instance);
  ThemeMode _themeMode = ThemeMode.light;
  late bool _showingSplash = !widget.skipSplash;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kThemeMode);
    if (!mounted) return;
    setState(() {
      _themeMode = switch (raw) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      };
    });
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeMode, mode.name);
  }

  void _openLogin(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => LoginScreen(
          auth: widget.auth,
          onSuccess: () => _goHome(ctx),
          onCreateAccount: () {
            Navigator.of(ctx).pop();
            _startOnboarding(context);
          },
        ),
      ),
    );
  }

  void _startOnboarding(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (c1) => PhoneScreen(
          auth: widget.auth,
          onContinue: () => Navigator.of(c1).push(
            MaterialPageRoute<void>(
              builder: (c2) => ThemeScreen(
                themeMode: _themeMode,
                onThemeModeChanged: _setThemeMode,
                onContinue: () => Navigator.of(c2).push(
                  MaterialPageRoute<void>(
                    builder: (c3) => RoleScreen(
                      auth: widget.auth,
                      onContinue: () => Navigator.of(c3).push(
                        MaterialPageRoute<void>(
                          builder: (c4) => ProfileScreen(
                            auth: widget.auth,
                            onContinue: () => Navigator.of(c4).push(
                              MaterialPageRoute<void>(
                                builder: (c5) => PermissionsScreen(
                                  auth: widget.auth,
                                  onComplete: () => _goHome(c5),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _goHome(BuildContext context) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {});
  }

  @override
  void dispose() {
    _callService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lafzio',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navKey,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode,
      builder: (context, child) {
        return Stack(
          children: [
            if (child != null) child,
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Material(
                color: Colors.transparent,
                child: ListenableBuilder(
                  listenable: widget.dangerService,
                  builder: (context, _) => DangerAlertBanner(
                    detection: widget.dangerService.activeAlert,
                    onDismiss: widget.dangerService.dismissAlert,
                  ),
                ),
              ),
            ),
          ],
        );
      },
      home: ListenableBuilder(
        listenable: widget.auth,
        builder: (context, _) {
          if (_showingSplash) {
            return SplashScreen(
              onFinished: () {
                if (mounted) setState(() => _showingSplash = false);
              },
            );
          }
          if (widget.auth.isLoggedIn) {
            return AppShell(
              auth: widget.auth,
              callService: _callService,
              dangerService: widget.dangerService,
              themeMode: _themeMode,
              onThemeModeChanged: _setThemeMode,
              onLoggedOut: () => setState(() {}),
            );
          }
          return Builder(
            builder: (ctx) => GetStartedScreen(
              onGetStarted: () => _startOnboarding(ctx),
              onAlreadyHaveAccount: () => _openLogin(ctx),
            ),
          );
        },
      ),
    );
  }
}
