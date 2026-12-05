import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glass_container.dart';

/// Normal WhatsApp-style video call bottom control bar matching Lafzio glass style.
class CallControls extends StatelessWidget {
  const CallControls({
    super.key,
    required this.isMuted,
    required this.isCameraOn,
    required this.onToggleMute,
    required this.onToggleCamera,
    required this.onSwitchCamera,
    required this.onEndCall,
  });

  final bool isMuted;
  final bool isCameraOn;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleCamera;
  final VoidCallback onSwitchCamera;
  final VoidCallback onEndCall;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _ControlBtn(
          icon: isMuted ? Icons.mic_off_rounded : Icons.mic_none_rounded,
          label: isMuted ? 'Unmute' : 'Mute',
          active: isMuted,
          onTap: onToggleMute,
        ),
        _ControlBtn(
          icon: isCameraOn
              ? Icons.videocam_outlined
              : Icons.videocam_off_outlined,
          label: isCameraOn ? 'Camera' : 'Cam off',
          active: !isCameraOn,
          onTap: onToggleCamera,
        ),
        _ControlBtn(
          icon: Icons.cameraswitch_outlined,
          label: 'Flip',
          onTap: onSwitchCamera,
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: onEndCall,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.danger,
                ),
                child: const Icon(
                  Icons.call_end_rounded,
                  size: 28,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text('End', style: TextStyle(fontSize: 11, color: c.sec)),
          ],
        ),
      ],
    );
  }
}

class _ControlBtn extends StatelessWidget {
  const _ControlBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: GlassContainer(
            width: 64,
            height: 64,
            borderRadius: 32,
            borderColor: active ? c.accent : null,
            child: Center(
              child: Icon(
                icon,
                size: 26,
                color: active ? c.accent : c.text,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: TextStyle(fontSize: 11, color: c.sec)),
      ],
    );
  }
}
