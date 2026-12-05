import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light, LafzioColors.light);
  static ThemeData dark() => _build(Brightness.dark, LafzioColors.dark);

  static ThemeData _build(Brightness brightness, LafzioColors c) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: c.bg,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.accent,
        onPrimary: c.onAccent,
        secondary: c.tileEar,
        onSecondary: c.onAccent,
        error: c.danger,
        onError: Colors.white,
        surface: c.bg,
        onSurface: c.text,
      ),
      dividerColor: c.sep,
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(color: c.secFaint),
      ),
      splashFactory: InkRipple.splashFactory,
      extensions: [c],
    );
  }
}
