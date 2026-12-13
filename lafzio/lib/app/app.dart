import 'package:flutter/material.dart';
import '../core/services/display_settings.dart';
import '../core/services/local_db_service.dart';
import '../core/services/permission_service.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/auth_controller.dart';
import '../features/call/call_service.dart';
import '../features/danger_alerts/danger_alert_banner.dart';
import '../features/danger_alerts/danger_alert_service.dart';
import '../features/danger_alerts/danger_lock_alert_screen.dart';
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
  final _navKey = GlobalKey<NavigatorState>();
  late final CallService _callService = CallService(LocalDbService.instance);
  final DisplaySettings _display = DisplaySettings();
  late bool _showingSplash = !widget.skipSplash;
  bool _showingPostLoginPermissions = false;

  @override
  void initState() {
    super.initState();
    _display.load();
  }

  void _openLogin(BuildContext context) {
    // Hold AppShell until post-login permissions check completes.
    _showingPostLoginPermissions = true;
    Navigator.of(context)
        .push(
      MaterialPageRoute<void>(
        builder: (ctx) => LoginScreen(
          auth: widget.auth,
          onSuccess: () => _finishLogin(ctx),
          onCreateAccount: () {
            _showingPostLoginPermissions = false;
            Navigator.of(ctx).pop();
            _startOnboarding(context);
          },
        ),
      ),
    )
        .whenComplete(() {
      if (mounted && _showingPostLoginPermissions && !widget.auth.isLoggedIn) {
        setState(() => _showingPostLoginPermissions = false);
      }
    });
  }

  Future<void> _finishLogin(BuildContext context) async {
    final allGranted = await PermissionService.areAllCorePermissionsGranted();
    if (!mounted) return;
    if (allGranted) {
      _showingPostLoginPermissions = false;
    }
    if (context.mounted) {
      _goHome(context);
    } else {
      setState(() {});
    }
  }

  void _startOnboarding(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (c1) => PhoneScreen(
          auth: widget.auth,
          onContinue: () => Navigator.of(c1).push(
            MaterialPageRoute<void>(
              builder: (c2) => ThemeScreen(
                themeMode: _display.themeMode,
                onThemeModeChanged: _display.setThemeMode,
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
    _display.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _display,
      builder: (context, _) => MaterialApp(
        title: 'Lafzio',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navKey,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: _display.themeMode,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(_display.textScale),
              disableAnimations:
                  mq.disableAnimations || _display.reduceMotion,
            ),
            child: Stack(
              children: [
                if (child != null) child,
                ListenableBuilder(
                  listenable: widget.dangerService,
                  builder: (context, _) {
                    final lockAlert = widget.dangerService.lockScreenAlert;
                    if (lockAlert != null) {
                      return Positioned.fill(
                        child: DangerLockAlertScreen(
                          detection: lockAlert,
                          onDismiss:
                              widget.dangerService.dismissLockScreenAlert,
                        ),
                      );
                    }
                    return Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: Material(
                        color: Colors.transparent,
                        child: DangerAlertBanner(
                          detection: widget.dangerService.activeAlert,
                          onDismiss: widget.dangerService.dismissAlert,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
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
              if (_showingPostLoginPermissions) {
                return PermissionsScreen(
                  auth: widget.auth,
                  isOnboarding: false,
                  onComplete: () =>
                      setState(() => _showingPostLoginPermissions = false),
                );
              }
              return AppShell(
                auth: widget.auth,
                callService: _callService,
                dangerService: widget.dangerService,
                displaySettings: _display,
                onLoggedOut: () =>
                    setState(() => _showingPostLoginPermissions = false),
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
      ),
    );
  }
}
