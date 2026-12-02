import 'package:flutter/material.dart';
import '../../ml/danger_sound_classifier.dart';

class DangerAlertBanner extends StatefulWidget {
  final DangerDetection? detection;
  final VoidCallback onDismiss;

  const DangerAlertBanner({
    super.key,
    required this.detection,
    required this.onDismiss,
  });

  @override
  State<DangerAlertBanner> createState() => _DangerAlertBannerState();
}

class _DangerAlertBannerState extends State<DangerAlertBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flashController;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _flashController.dispose();
    super.dispose();
  }

  IconData _iconFor(DangerType type) {
    switch (type) {
      case DangerType.siren:
        return Icons.emergency;
      case DangerType.fireAlarm:
        return Icons.local_fire_department;
      case DangerType.glassBreak:
        return Icons.broken_image;
      case DangerType.carHorn:
        return Icons.directions_car;
      case DangerType.scream:
        return Icons.record_voice_over;
    }
  }

  @override
  Widget build(BuildContext context) {
    final detection = widget.detection;
    if (detection == null) {
      return const SizedBox.shrink();
    }

    final confidencePct = (detection.confidence * 100).toStringAsFixed(0);

    return SafeArea(
      bottom: false,
      child: AnimatedBuilder(
        animation: _flashController,
        builder: (context, child) {
          final bgColor = Color.lerp(
            const Color(0xFFB71C1C),
            const Color(0xFFFF5252),
            _flashController.value,
          )!;
          final borderColor = Color.lerp(
            Colors.amberAccent,
            Colors.white,
            _flashController.value,
          )!;

          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black45,
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: child,
          );
        },
        child: Row(
          children: [
            Icon(
              _iconFor(detection.type),
              color: Colors.white,
              size: 32,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    detection.type.title.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${detection.rawLabel} ($confidencePct%) • ${detection.type.subtitle}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: widget.onDismiss,
              icon: const Icon(Icons.close, color: Colors.white),
              tooltip: 'Dismiss alert',
            ),
          ],
        ),
      ),
    );
  }
}