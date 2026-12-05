import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Gradient circular avatar with initials and optional online indicator.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.size = 52,
    this.isOnline = false,
    this.paletteIndex = 0,
  });

  final String name;
  final double size;
  final bool isOnline;
  final int paletteIndex;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gradients = [
      [const Color(0xFFA5CDFF), const Color(0xFF5B8EE0)],
      [const Color(0xFF7FE0CF), const Color(0xFF2E9487)],
      [const Color(0xFFFFB093), const Color(0xFFD4573F)],
      [c.avGoldA, c.avGoldB],
    ];
    final colors = gradients[paletteIndex.abs() % gradients.length];

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.35),
                blurRadius: 1,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            _initials,
            style: TextStyle(
              fontSize: size * 0.34,
              fontWeight: FontWeight.w700,
              color: c.avatarText,
            ),
          ),
        ),
        if (isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: size * 0.25,
              height: size * 0.25,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.green,
                border: Border.all(color: c.bg, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}
