import 'package:flutter/material.dart';

/// Vector rendering of the Lafzi speech-bubble mascot from `lafzio-onboarding.html`.
class LafziMascot extends StatelessWidget {
  const LafziMascot({
    super.key,
    this.size = 158,
    this.closeEyes = false,
  });

  final double size;
  final bool closeEyes;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: closeEyes ? 0.08 : 1.0),
      duration: const Duration(milliseconds: 180),
      builder: (context, eyeScaleY, _) => CustomPaint(
        size: Size.square(size),
        painter: _LafziMascotPainter(eyeScaleY: eyeScaleY),
      ),
    );
  }
}

class _LafziMascotPainter extends CustomPainter {
  const _LafziMascotPainter({this.eyeScaleY = 1.0});

  final double eyeScaleY;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0;
    canvas.save();
    canvas.scale(s, s);

    final bubblePath = Path()
      ..moveTo(52, 11)
      ..cubicTo(77, 11, 91, 27, 91, 46)
      ..cubicTo(91, 65, 77, 78, 57, 78)
      ..lineTo(49, 78)
      ..cubicTo(44, 78, 41, 79, 38, 82)
      ..lineTo(28, 91)
      ..cubicTo(26, 93, 24, 92, 25, 89)
      ..lineTo(29, 77)
      ..cubicTo(17, 71, 9, 60, 9, 45)
      ..cubicTo(9, 25, 26, 11, 52, 11)
      ..close();

    // Drop shadow
    canvas.drawShadow(bubblePath, const Color(0x520A6CF5), 10, false);

    // Cyan-to-blue gradient fill
    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF5BE0FF), Color(0xFF2D86FF)],
      ).createShader(const Rect.fromLTWH(9, 11, 82, 81));
    canvas.drawPath(bubblePath, bodyPaint);

    // Gloss highlight
    canvas.save();
    canvas.clipPath(bubblePath);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(40, 18), width: 68, height: 28),
      Paint()..color = Colors.white.withValues(alpha: 0.28),
    );
    canvas.restore();

    // Eyes (animated scaleY around y=42 for shy/blink effect)
    final whitePaint = Paint()..color = Colors.white;
    final pupilPaint = Paint()..color = const Color(0xFF0A2A6B);

    canvas.save();
    canvas.translate(0, 42);
    canvas.scale(1, eyeScaleY);
    canvas.translate(0, -42);
    for (final cx in [38.0, 64.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, 42), width: 19, height: 22),
        whitePaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx + 2.2, 39.6), width: 10, height: 12.4),
        pupilPaint,
      );
      canvas.drawCircle(Offset(cx + 3.8, 37.6), 1.7, whitePaint);
    }
    canvas.restore();

    // Smile
    final smilePath = Path()
      ..moveTo(44, 58)
      ..quadraticBezierTo(50, 63, 56, 58);
    canvas.drawPath(
      smilePath,
      Paint()
        ..color = const Color(0xFF0A2A6B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );

    // Waving hand badge (bottom-right)
    canvas.save();
    canvas.translate(73, 69);
    canvas.rotate(14 * 3.14159265 / 180);
    canvas.scale(0.5, 0.5);
    canvas.translate(-50, -50);

    for (final pass in [
      (color: const Color(0xFF0A1A4A), stroke: 23.4),
      (color: Colors.white, stroke: 9.4),
    ]) {
      final strokePaint = Paint()
        ..color = pass.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = pass.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final fingers = [
        (const Offset(38, 54), const Offset(33.9, 28.3)),
        (const Offset(48, 54), const Offset(46.3, 22.0)),
        (const Offset(58.5, 54), const Offset(60.0, 25.0)),
        (const Offset(68, 54), const Offset(72.2, 32.4)),
        (const Offset(34, 62), const Offset(23.5, 50.5)),
      ];
      for (final f in fingers) {
        canvas.drawLine(f.$1, f.$2, strokePaint);
      }

      final palm = Path()
        ..moveTo(33.3, 52)
        ..lineTo(72.8, 52)
        ..lineTo(72.8, 60)
        ..cubicTo(72.8, 70, 65, 76, 53, 76)
        ..cubicTo(41, 76, 33.3, 70, 33.3, 60)
        ..close();
      canvas.drawPath(palm, Paint()..color = pass.color);
      canvas.drawPath(palm, strokePaint);
    }
    canvas.restore();

    // Wave arcs beside hand
    final wavePaint = Paint()
      ..color = const Color(0xFF5BE0FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(86, 52)
        ..quadraticBezierTo(90, 57, 86, 62),
      wavePaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(91, 48)
        ..quadraticBezierTo(98, 57, 91, 66),
      wavePaint,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LafziMascotPainter oldDelegate) =>
      oldDelegate.eyeScaleY != eyeScaleY;
}
