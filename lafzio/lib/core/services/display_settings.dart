import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted appearance and accessibility display settings (`Theme & Display`).
class DisplaySettings extends ChangeNotifier {
  static const _kThemeMode = 'app_theme_mode';
  static const _kTextScale = 'app_text_scale';
  static const _kSignHints = 'app_sign_hints';
  static const _kReduceMotion = 'app_reduce_motion';

  ThemeMode _themeMode = ThemeMode.light;
  double _textScale = 1.0;
  bool _signHints = true;
  bool _reduceMotion = false;

  ThemeMode get themeMode => _themeMode;
  double get textScale => _textScale;
  bool get signHints => _signHints;
  bool get reduceMotion => _reduceMotion;

  String get textScaleLabel {
    if (_textScale < 0.97) return 'Small';
    if (_textScale < 1.08) return 'Default';
    if (_textScale < 1.2) return 'Large';
    return 'Largest';
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _themeMode = switch (prefs.getString(_kThemeMode)) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    _textScale = (prefs.getDouble(_kTextScale) ?? 1.0).clamp(0.9, 1.3);
    _signHints = prefs.getBool(_kSignHints) ?? true;
    _reduceMotion = prefs.getBool(_kReduceMotion) ?? false;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kThemeMode, mode.name);
  }

  Future<void> setTextScale(double scale) async {
    final clamped = (scale.clamp(0.9, 1.3) * 20).round() / 20.0;
    if (_textScale == clamped) return;
    _textScale = clamped;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kTextScale, clamped);
  }

  Future<void> setSignHints(bool value) async {
    if (_signHints == value) return;
    _signHints = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSignHints, value);
  }

  Future<void> setReduceMotion(bool value) async {
    if (_reduceMotion == value) return;
    _reduceMotion = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kReduceMotion, value);
  }
}
