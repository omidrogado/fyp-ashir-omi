import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'glass_container.dart';

/// Rounded pill chip matching `.chip` in the HTML UI.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.highlighted = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(
            icon,
            size: 15,
            color: highlighted ? c.onAccent : c.accent,
          ),
          const SizedBox(width: 6),
        ],
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: highlighted ? c.onAccent : c.text,
          ),
        ),
      ],
    );

    if (highlighted) {
      return GestureDetector(
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: c.accent,
            borderRadius: BorderRadius.circular(17),
          ),
          alignment: Alignment.center,
          child: content,
        ),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: GlassContainer(
        height: 34,
        borderRadius: 17,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Center(child: content),
      ),
    );
  }
}
