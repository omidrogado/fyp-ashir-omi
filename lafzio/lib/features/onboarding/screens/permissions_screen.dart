import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/progress_steps.dart';
import '../../auth/auth_controller.dart';

/// Permissions screen matching `8. Permissions` in `lafzio-onboarding.html`.
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({
    super.key,
    required this.auth,
    required this.onComplete,
  });

  final AuthController auth;
  final VoidCallback onComplete;

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  bool _camera = false;
  bool _mic = false;
  bool _notifications = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final cam = await PermissionService.isCameraGranted();
    final mic = await PermissionService.isMicGranted();
    final notif = await PermissionService.isNotificationGranted();
    if (mounted) {
      setState(() {
        _camera = cam;
        _mic = mic;
        _notifications = notif;
      });
    }
  }

  Future<void> _finish() async {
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
      builder: (context, _) => Scaffold(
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
                const OnboardingTopBar(currentStep: 4, totalSteps: 4),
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
                          'Lafzio needs these for video calls, notifications, and on-device danger sound alerts.',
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
                                  final ok = await PermissionService.requestCamera();
                                  if (mounted) setState(() => _camera = ok);
                                },
                              ),
                            ),
                            GroupedRow(
                              icon: Icons.mic_none_rounded,
                              tileColor: c.tileEar,
                              title: 'Microphone',
                              subtitle: 'Calls and on-device danger-sound alerts',
                              trailing: _AllowChip(
                                granted: _mic,
                                onTap: () async {
                                  final ok = await PermissionService.requestMic();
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
                                  final ok =
                                      await PermissionService.requestNotifications();
                                  if (mounted) setState(() => _notifications = ok);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        GroupedCard(
                          children: [
                            GroupedRow(
                              icon: Icons.vibration_rounded,
                              tileColor: c.tileType,
                              title: 'Haptic alerts',
                              subtitle:
                                  'Feel a distinct buzz for messages, calls & danger',
                              trailing: _ActionPill(
                                label: 'Try it',
                                onTap: () => HapticFeedback.heavyImpact(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            'Sound analysis stays on your phone. No audio is sent to our servers.',
                            style: TextStyle(fontSize: 13, color: c.sec),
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
      ),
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
