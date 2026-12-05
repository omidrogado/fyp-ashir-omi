import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Selectable role card matching `5. How do you communicate?` in `lafzio-onboarding.html`.
class RoleCard extends StatelessWidget {
  const RoleCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.tileColor,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final Color tileColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: c.groupBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? c.accent : Colors.transparent,
            width: 2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: c.accentSoft,
                    blurRadius: 0,
                    spreadRadius: 4,
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: tileColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 26, color: c.onAccent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: c.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 14, color: c.sec),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? c.accent : Colors.transparent,
                    border: selected
                        ? null
                        : Border.all(color: c.secFaint, width: 1.5),
                  ),
                  child: selected
                      ? Icon(Icons.check_rounded, size: 15, color: c.onAccent)
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 0.5, thickness: 0.5, color: c.sep),
            const SizedBox(height: 12),
            Text(
              description,
              style: TextStyle(fontSize: 14, height: 1.45, color: c.sec),
            ),
          ],
        ),
      ),
    );
  }
}
