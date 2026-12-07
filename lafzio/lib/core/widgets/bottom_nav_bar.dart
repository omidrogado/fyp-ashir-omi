import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'glass_container.dart';

/// Floating 5-tab glassmorphic navigation bar matching `.nav.g` in `lafzio-ui.html`.
class LafzioBottomNavBar extends StatefulWidget {
  const LafzioBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.chatsBadgeCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final int chatsBadgeCount;

  @override
  State<LafzioBottomNavBar> createState() => _LafzioBottomNavBarState();
}

class _LafzioBottomNavBarState extends State<LafzioBottomNavBar>
    with SingleTickerProviderStateMixin {
  static const _items = [
    (label: 'Chats', icon: Icons.chat_bubble_outline_rounded),
    (label: 'Calls', icon: Icons.videocam_outlined),
    (label: 'Signs', icon: Icons.pan_tool_outlined),
    (label: 'Translate', icon: Icons.view_in_ar_outlined),
    (label: 'Me', icon: Icons.person_outline_rounded),
  ];

  late final AnimationController _enterCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1650),
  )..forward();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _enterCtrl.value = 1.0;
    }
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final navT = CurvedAnimation(
      parent: _enterCtrl,
      curve: const Interval(0.27, 0.70, curve: Curves.easeOutCubic),
    );
    final badgeT = CurvedAnimation(
      parent: _enterCtrl,
      curve: const Interval(0.67, 1.0, curve: Curves.easeOutBack),
    );

    return AnimatedBuilder(
      animation: _enterCtrl,
      builder: (context, child) {
        final v = navT.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 46.0 * (1.0 - v)),
            child: child,
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        child: GlassContainer(
          height: 70,
          borderRadius: 35,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(_items.length, (i) {
              final item = _items[i];
              final active = i == widget.currentIndex;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 64,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    color: active ? c.navActiveBg : Colors.transparent,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedScale(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutBack,
                            scale: active ? 1.08 : 1.0,
                            child: Icon(
                              item.icon,
                              size: 22,
                              color: active ? c.accent : c.sec,
                            ),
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
                      if (i == 0 && widget.chatsBadgeCount > 0)
                        Positioned(
                          top: 2,
                          right: 10,
                          child: AnimatedBuilder(
                            animation: badgeT,
                            builder: (context, badge) => Transform.scale(
                              scale: badgeT.value.clamp(0.0, 1.3),
                              child: badge,
                            ),
                            child: Container(
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 18,
                              ),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 5),
                              decoration: BoxDecoration(
                                color: c.accent,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(color: c.bg, width: 2),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                widget.chatsBadgeCount > 99
                                    ? '99+'
                                    : '${widget.chatsBadgeCount}',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: c.onAccent,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
