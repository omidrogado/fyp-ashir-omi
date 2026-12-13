import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/services/push_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_avatar.dart';

/// Visual incoming-call screen designed so deaf users never rely on ringtones (SRDS LFR-019).
class IncomingCallScreen extends StatefulWidget {
  const IncomingCallScreen({
    super.key,
    required this.callerName,
    required this.onAccept,
    required this.onDecline,
    this.callerAvatarUrl,
    this.paletteIndex = 0,
    this.resolveAvatar,
  });

  final String callerName;
  final String? callerAvatarUrl;
  final int paletteIndex;
  final Future<String?> Function()? resolveAvatar;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  late String? _avatarUrl = widget.callerAvatarUrl;

  @override
  void initState() {
    super.initState();
    unawaited(PushService.instance.setCallScreenActive(true));
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    HapticFeedback.heavyImpact();
    if (_avatarUrl == null && widget.resolveAvatar != null) {
      unawaited(
        widget.resolveAvatar!().then((url) {
          if (mounted && url != null && url.isNotEmpty) {
            setState(() => _avatarUrl = url);
          }
        }),
      );
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    unawaited(PushService.instance.setCallScreenActive(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.2),
            radius: 0.95,
            colors: [c.accentSoft, c.bg],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 48, 32, 44),
            child: Column(
              children: [
                Text(
                  'INCOMING VIDEO CALL',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: c.accent,
                  ),
                ),
                const Spacer(),
                ScaleTransition(
                  scale: Tween(begin: 0.96, end: 1.06).animate(
                    CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.accentSoft,
                    ),
                    child: AppAvatar(
                      name: widget.callerName,
                      size: 112,
                      paletteIndex: widget.paletteIndex,
                      avatarUrl: _avatarUrl,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  widget.callerName,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Lafzio Video Call',
                  style: TextStyle(fontSize: 15, color: c.sec),
                ),
                const Spacer(flex: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _CallAction(
                      icon: Icons.call_end_rounded,
                      label: 'Decline',
                      color: c.danger,
                      onTap: widget.onDecline,
                    ),
                    _CallAction(
                      icon: Icons.videocam_rounded,
                      label: 'Accept',
                      color: c.green,
                      onTap: widget.onAccept,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CallAction extends StatelessWidget {
  const _CallAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            child: Icon(icon, size: 32, color: Colors.white),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: c.text,
          ),
        ),
      ],
    );
  }
}
