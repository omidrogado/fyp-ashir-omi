import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'glass_container.dart';

/// Floating 5-tab glassmorphic navigation bar matching `.nav.g` in `lafzio-ui.html`.
class LafzioBottomNavBar extends StatelessWidget {
  const LafzioBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const _items = [
    (label: 'Chats', icon: Icons.chat_bubble_outline_rounded),
    (label: 'Calls', icon: Icons.videocam_outlined),
    (label: 'Signs', icon: Icons.pan_tool_outlined),
    (label: 'Translate', icon: Icons.view_in_ar_outlined),
    (label: 'Me', icon: Icons.person_outline_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: GlassContainer(
        height: 70,
        borderRadius: 35,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(_items.length, (i) {
            final item = _items[i];
            final active = i == currentIndex;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 64,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  color: active ? c.navActiveBg : Colors.transparent,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.icon,
                      size: 22,
                      color: active ? c.accent : c.sec,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: active ? c.accent : c.sec,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
