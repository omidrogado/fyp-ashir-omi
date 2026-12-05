import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'glass_container.dart';

/// Circular 44x44 glass icon button matching `.gb.g` in the HTML UI.
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 44,
    this.iconSize = 22,
    this.semanticLabel,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final String? semanticLabel;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onTap,
        child: GlassContainer(
          width: size,
          height: size,
          borderRadius: size / 2,
          borderColor: c.hairline,
          borderWidth: 0.6,
          child: Center(
            child: Icon(
              icon,
              size: iconSize,
              color: iconColor ?? c.text,
            ),
          ),
        ),
      ),
    );
  }
}
