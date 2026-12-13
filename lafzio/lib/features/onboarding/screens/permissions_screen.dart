import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/progress_steps.dart';
import '../../auth/auth_controller.dart';

/// Permissions setup screen shown at the end of signup onboarding, or right
/// after login on a device that still lacks required permissions.
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({
    super.key,
    required this.auth,
    required this.onComplete,
    this.isOnboarding = true,
  });

  final AuthController auth;
  final VoidCallback onComplete;
  final bool isOnboarding;

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  bool _camera = false;
  bool _mic = false;
  bool _notifications = false;
  bool _lockScreenCalls = false;
  bool _unrestrictedBattery = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final results = await Future.wait([
      PermissionService.isCameraGranted(),
      PermissionService.isMicGranted(),
      PermissionService.isNotificationGranted(),
      PermissionService.isFullScreenCallAllowed(),
      PermissionService.isBatteryOptimizationIgnored(),
    ]);
    if (mounted) {
      setState(() {
        _camera = results[0];
        _mic = results[1];
        _notifications = results[2];
        _lockScreenCalls = results[3];
        _unrestrictedBattery = results[4];
      });
    }
  }

  Future<void> _markPrompted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('prompted_fsi_v1', true);
    } catch (_) {}
  }

  Future<void> _finish() async {
    await _markPrompted();
    if (!widget.isOnboarding) {
      if (mounted) widget.onComplete();
      return;
    }
    final ok = await widget.auth.completeRegistration();
    if (!mounted) return;
    if (ok) {
      widget.onComplete();
    } else if (widget.auth.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.auth.error!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: widget.auth,
      builder: (context, _) {
        final content = Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -1.05),
                radius: 1.25,
                colors: [c.accentSoft, c.bg],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  if (widget.isOnboarding)
                    const OnboardingTopBar(currentStep: 5, totalSteps: 5)
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _finish,
                          child: Text(
                            'Skip for now',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: c.sec,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GlassContainer(
                            width: 64,
                            height: 64,
                            borderRadius: 20,
                            child: Center(
                              child: Icon(
                                Icons.shield_outlined,
                                size: 28,
                                color: c.accent,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Allow a few things',
                            style: AppTextStyles.onboardingTitle(c.text),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Lafzio needs these for video calls, lock-screen call wakeups, notifications, and on-device danger sound alerts.',
                            style: AppTextStyles.body(c.sec),
                          ),
                          const SizedBox(height: 22),
                          GroupedCard(
                            children: [
                              GroupedRow(
                                icon: Icons.camera_alt_outlined,
                                tileColor: c.tileLock,
                                title: 'Camera',
                                subtitle: 'Runs 1-to-1 video calls',
                                trailing: _AllowChip(
                                  granted: _camera,
                                  onTap: () async {
                                    final ok =
                                        await PermissionService.requestCamera();
                                    if (mounted) setState(() => _camera = ok);
                                  },
                                ),
                              ),
                              GroupedRow(
                                icon: Icons.mic_none_rounded,
                                tileColor: c.tileEar,
                                title: 'Microphone',
                                subtitle:
                                    'Calls and on-device danger-sound alerts',
                                trailing: _AllowChip(
                                  granted: _mic,
                                  onTap: () async {
                                    final ok =
                                        await PermissionService.requestMic();
                                    if (mounted) setState(() => _mic = ok);
                                  },
                                ),
                              ),
                              GroupedRow(
                                icon: Icons.notifications_none_rounded,
                                tileColor: c.tileBell,
                                title: 'Notifications',
                                subtitle: 'Messages, calls & danger alerts',
                                trailing: _AllowChip(
                                  granted: _notifications,
                                  onTap: () async {
                                    final ok = await PermissionService
                                        .requestNotifications();
                                    if (mounted) {
                                      setState(() => _notifications = ok);
                                    }
                                  },
                                ),
                              ),
                              GroupedRow(
                                icon: Icons.phone_in_talk_outlined,
                                tileColor: c.tileHelp,
                                title: 'Lock-screen calls',
                                subtitle:
                                    'Wake phone & show full-screen calls',
                                trailing: _AllowChip(
                                  granted: _lockScreenCalls,
                                  onTap: () async {
                                    await PermissionService
                                        .openFullScreenCallSettings();
                                    await _refresh();
                                  },
                                ),
                              ),
                              GroupedRow(
                                icon: Icons.battery_saver_outlined,
                                tileColor: c.tileType,
                                title: 'Unrestricted background',
                                subtitle:
                                    'Receive calls & messages when app is closed',
                                trailing: _AllowChip(
                                  granted: _unrestrictedBattery,
                                  onTap: () async {
                                    final ok = await PermissionService
                                        .requestIgnoreBatteryOptimization();
                                    if (mounted) {
                                      setState(() => _unrestrictedBattery = ok);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Sound analysis stays on your phone. On Xiaomi, Oppo, or Vivo phones, also allow "Show on lock screen" and "Autostart" in App Settings.',
                                  style: TextStyle(fontSize: 13, color: c.sec),
                                ),
                                const SizedBox(height: 6),
                                GestureDetector(
                                  onTap: () =>
                                      PermissionService.openSystemAppSettings(),
                                  child: Text(
                                    'Open App Settings',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: c.accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: PrimaryButton(
                      label: 'Open Lafzio',
                      isLoading: widget.auth.isLoading,
                      onPressed: _finish,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        if (widget.isOnboarding) return content;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _finish();
          },
          child: content,
        );
      },
    );
  }
}

class _AllowChip extends StatelessWidget {
  const _AllowChip({required this.granted, required this.onTap});

  final bool granted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (granted) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_rounded, size: 16, color: c.green),
          const SizedBox(width: 4),
          Text(
            'Allowed',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: c.green,
            ),
          ),
        ],
      );
    }
    return _ActionPill(label: 'Allow', onTap: onTap);
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: c.accentSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: c.accent,
          ),
        ),
      ),
    );
  }
}
