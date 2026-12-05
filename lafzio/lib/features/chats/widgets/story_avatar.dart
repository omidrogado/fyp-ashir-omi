import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_avatar.dart';

/// Quick-access contact circle row item at the top of `ChatsScreen`.
class StoryAvatar extends StatelessWidget {
  const StoryAvatar({
    super.key,
    required this.name,
    required this.onTap,
    this.isOnline = true,
    this.paletteIndex = 0,
  });

  final String name;
  final VoidCallback onTap;
  final bool isOnline;
  final int paletteIndex;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 82,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppAvatar(
              name: name,
              size: 66,
              isOnline: isOnline,
              paletteIndex: paletteIndex,
            ),
            const SizedBox(height: 6),
            Text(
              name.split(' ').first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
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
