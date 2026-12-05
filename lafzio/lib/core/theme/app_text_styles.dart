import 'package:flutter/material.dart';

/// Typography styles matching the HTML UI (`SF Pro Text` / `Inter` feel).
class AppTextStyles {
  AppTextStyles._();

  static TextStyle largeTitle(Color color) => TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.0,
        height: 1.1,
        color: color,
      );

  static TextStyle onboardingTitle(Color color) => TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.9,
        height: 1.12,
        color: color,
      );

  static TextStyle sectionTitle(Color color) => TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: color,
      );

  static TextStyle body(Color color) => TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.18,
        height: 1.35,
        color: color,
      );

  static TextStyle bodyBold(Color color) => TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.18,
        color: color,
      );

  static TextStyle secondary(Color color) => TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.15,
        height: 1.35,
        color: color,
      );

  static TextStyle caption(Color color) => TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: color,
      );
}
