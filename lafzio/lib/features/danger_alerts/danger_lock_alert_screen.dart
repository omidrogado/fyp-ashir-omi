import 'package:flutter/material.dart';
import '../../ml/danger_sound_classifier.dart';

/// Full-screen flashing emergency overlay shown when a hazard sound wakes a
/// locked phone or launches Lafzio from a background/closed danger alert.
class DangerLockAlertScreen extends StatefulWidget {
  const DangerLockAlertScreen({
    super.key,
    required this.detection,
    required this.onDismiss,
  });

  final DangerDetection detection;
  final VoidCallback onDismiss;

  @override
  State<DangerLockAlertScreen> createState() => _DangerLockAlertScreenState();
}

class _DangerLockAlertScreenState extends State<DangerLockAlertScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  IconData _iconFor(DangerType type) => switch (type) {
        DangerType.siren => Icons.emergency_rounded,
        DangerType.fireAlarm => Icons.local_fire_department_rounded,
        DangerType.glassBreak => Icons.warning_amber_rounded,
        DangerType.carHorn => Icons.directions_car_rounded,
        DangerType.scream => Icons.record_voice_over_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final d = widget.detection;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final bg = Color.lerp(
          const Color(0xFF7F0000),
          const Color(0xFFD50000),
          _pulse.value,
        )!;
        final ring = Color.lerp(
          const Color(0xFFFFD54F),
          Colors.white,
          _pulse.value,
        )!;

        return Material(
          color: bg,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 32, 28, 36),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: ring, width: 1.5),
                    ),
                    child: const Text(
                      'LAFZIO SOUND ALERT',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 128,
                    height: 128,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.16),
                      border: Border.all(color: ring, width: 4),
                    ),
                    child: Icon(
                      _iconFor(d.type),
                      size: 64,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    d.type.title.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${d.rawLabel} · ${d.matchStrengthLabel}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFFFECB3),
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${d.type.subtitle}. Check your surroundings.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      height: 1.4,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFFB71C1C),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(29),
                        ),
                      ),
                      onPressed: widget.onDismiss,
                      child: const Text(
                        'Dismiss Alert',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
