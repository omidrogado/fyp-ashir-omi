import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_avatar.dart';

/// Shared gradient-ring avatar used by both expanded live stories and the collapsed top mini stack.
class StoryRingAvatar extends StatelessWidget {
  const StoryRingAvatar({
    super.key,
    required this.name,
    this.size = 66,
    this.ringWidth = 3,
    this.gapWidth = 2.5,
    this.isOnline = false,
    this.showGlow = true,
    this.paletteIndex = 0,
    this.avatarUrl,
  });

  final String name;
  final double size;
  final double ringWidth;
  final double gapWidth;
  final bool isOnline;
  final bool showGlow;
  final int paletteIndex;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final innerSize = size - (ringWidth + gapWidth) * 2;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(ringWidth),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: const [0.0, 0.55, 1.0],
              colors: [const Color(0xFF5BE0FF), c.accent, const Color(0xFF7B5CD6)],
            ),
            boxShadow: showGlow
                ? [
                    BoxShadow(
                      color: c.accentGlow.withValues(alpha: 0.42),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Container(
            padding: EdgeInsets.all(gapWidth),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.bg,
            ),
            child: AppAvatar(
              name: name,
              size: innerSize,
              paletteIndex: paletteIndex,
              avatarUrl: avatarUrl,
            ),
          ),
        ),
        if (isOnline)
          Positioned(
            right: 0,
            bottom: 1,
            child: Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.green,
                border: Border.all(color: c.bg, width: 2.5),
              ),
            ),
          ),
      ],
    );
  }
}

/// Quick-access contact circle row item at the top of `ChatsScreen`.
class StoryAvatar extends StatelessWidget {
  const StoryAvatar({
    super.key,
    required this.name,
    required this.onTap,
    this.isOnline = true,
    this.paletteIndex = 0,
    this.avatarUrl,
  });

  final String name;
  final VoidCallback onTap;
  final bool isOnline;
  final int paletteIndex;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 68,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StoryRingAvatar(
              name: name,
              size: 66,
              isOnline: isOnline,
              paletteIndex: paletteIndex,
              avatarUrl: avatarUrl,
            ),
            const SizedBox(height: 7),
            Text(
              name.split(' ').first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: c.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
