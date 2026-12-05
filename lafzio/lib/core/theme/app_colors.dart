import 'package:flutter/material.dart';

/// Design tokens mirrored directly from `lafzio-ui.html` and `lafzio-onboarding.html`.
@immutable
class LafzioColors extends ThemeExtension<LafzioColors> {
  const LafzioColors({
    required this.bg,
    required this.bgGrouped,
    required this.text,
    required this.sec,
    required this.secFaint,
    required this.accent,
    required this.accentSoft,
    required this.accentGlow,
    required this.onAccent,
    required this.outA,
    required this.outB,
    required this.bubbleIn,
    required this.groupBg,
    required this.card,
    required this.raised,
    required this.sep,
    required this.hairline,
    required this.searchBg,
    required this.glassTop,
    required this.glassBottom,
    required this.glassBorder,
    required this.navActiveBg,
    required this.segActive,
    required this.ringTrack,
    required this.green,
    required this.danger,
    required this.stage,
    required this.avGoldA,
    required this.avGoldB,
    required this.avatarText,
    required this.tileEar,
    required this.tileBell,
    required this.tileLock,
    required this.tileType,
    required this.tileHelp,
  });

  final Color bg;
  final Color bgGrouped;
  final Color text;
  final Color sec;
  final Color secFaint;
  final Color accent;
  final Color accentSoft;
  final Color accentGlow;
  final Color onAccent;
  final Color outA;
  final Color outB;
  final Color bubbleIn;
  final Color groupBg;
  final Color card;
  final Color raised;
  final Color sep;
  final Color hairline;
  final Color searchBg;
  final Color glassTop;
  final Color glassBottom;
  final Color glassBorder;
  final Color navActiveBg;
  final Color segActive;
  final Color ringTrack;
  final Color green;
  final Color danger;
  final Color stage;
  final Color avGoldA;
  final Color avGoldB;
  final Color avatarText;
  final Color tileEar;
  final Color tileBell;
  final Color tileLock;
  final Color tileType;
  final Color tileHelp;

  static const light = LafzioColors(
    bg: Color(0xFFFFFFFF),
    bgGrouped: Color(0xFFF2F2F7),
    text: Color(0xFF000000),
    sec: Color(0x9E3C3C43),
    secFaint: Color(0x593C3C43),
    accent: Color(0xFF0A6CF5),
    accentSoft: Color(0x240A6CF5),
    accentGlow: Color(0x800A6CF5),
    onAccent: Color(0xFFFFFFFF),
    outA: Color(0xFF2F8BFF),
    outB: Color(0xFF0A6CF5),
    bubbleIn: Color(0xFFE9E9EB),
    groupBg: Color(0xFFFFFFFF),
    card: Color(0xFFF2F2F7),
    raised: Color(0xFFE5E5EA),
    sep: Color(0x2E3C3C43),
    hairline: Color(0x243C3C43),
    searchBg: Color(0x1F767680),
    glassTop: Color(0xB8FFFFFF),
    glassBottom: Color(0x6BE0ECFF),
    glassBorder: Color(0x290A6CF5),
    navActiveBg: Color(0x1F0A6CF5),
    segActive: Color(0xFFFFFFFF),
    ringTrack: Color(0x2E3C3C43),
    green: Color(0xFF1A8A3C),
    danger: Color(0xFFE5342A),
    stage: Color(0xFFE6F0FF),
    avGoldA: Color(0xFFF7D37E),
    avGoldB: Color(0xFFBF8C2E),
    avatarText: Color(0xFF1A1A1C),
    tileEar: Color(0xFF1D9A8A),
    tileBell: Color(0xFFE5442C),
    tileLock: Color(0xFF4C6EA8),
    tileType: Color(0xFF6E6E73),
    tileHelp: Color(0xFF1A8A3C),
  );

  static const dark = LafzioColors(
    bg: Color(0xFF171717),
    bgGrouped: Color(0xFF171717),
    text: Color(0xFFE8E8EC),
    sec: Color(0x9EEBEBF5),
    secFaint: Color(0x66EBEBF5),
    accent: Color(0xFF5AA9FF),
    accentSoft: Color(0x245AA9FF),
    accentGlow: Color(0x805AA9FF),
    onAccent: Color(0xFF14100A),
    outA: Color(0xFF7DBBFF),
    outB: Color(0xFF4A98F0),
    bubbleIn: Color(0xFF232326),
    groupBg: Color(0xFF232326),
    card: Color(0xFF232326),
    raised: Color(0xFF303034),
    sep: Color(0x8C545458),
    hairline: Color(0x33FFFFFF),
    searchBg: Color(0x3D767680),
    glassTop: Color(0x2BFFFFFF),
    glassBottom: Color(0x0DFFFFFF),
    glassBorder: Color(0x33FFFFFF),
    navActiveBg: Color(0x21FFFFFF),
    segActive: Color(0x2EFFFFFF),
    ringTrack: Color(0x40FFFFFF),
    green: Color(0xFF32D74B),
    danger: Color(0xFFE5342A),
    stage: Color(0xFF1E2634),
    avGoldA: Color(0xFFE4DECF),
    avGoldB: Color(0xFF958D7C),
    avatarText: Color(0xFF14100A),
    tileEar: Color(0xFF6FD6C4),
    tileBell: Color(0xFFFF9C7A),
    tileLock: Color(0xFF8DB8FF),
    tileType: Color(0xFFC7C7CC),
    tileHelp: Color(0xFFE4DECF),
  );

  @override
  LafzioColors copyWith({
    Color? bg,
    Color? bgGrouped,
    Color? text,
    Color? sec,
    Color? secFaint,
    Color? accent,
    Color? accentSoft,
    Color? accentGlow,
    Color? onAccent,
    Color? outA,
    Color? outB,
    Color? bubbleIn,
    Color? groupBg,
    Color? card,
    Color? raised,
    Color? sep,
    Color? hairline,
    Color? searchBg,
    Color? glassTop,
    Color? glassBottom,
    Color? glassBorder,
    Color? navActiveBg,
    Color? segActive,
    Color? ringTrack,
    Color? green,
    Color? danger,
    Color? stage,
    Color? avGoldA,
    Color? avGoldB,
    Color? avatarText,
    Color? tileEar,
    Color? tileBell,
    Color? tileLock,
    Color? tileType,
    Color? tileHelp,
  }) {
    return LafzioColors(
      bg: bg ?? this.bg,
      bgGrouped: bgGrouped ?? this.bgGrouped,
      text: text ?? this.text,
      sec: sec ?? this.sec,
      secFaint: secFaint ?? this.secFaint,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentGlow: accentGlow ?? this.accentGlow,
      onAccent: onAccent ?? this.onAccent,
      outA: outA ?? this.outA,
      outB: outB ?? this.outB,
      bubbleIn: bubbleIn ?? this.bubbleIn,
      groupBg: groupBg ?? this.groupBg,
      card: card ?? this.card,
      raised: raised ?? this.raised,
      sep: sep ?? this.sep,
      hairline: hairline ?? this.hairline,
      searchBg: searchBg ?? this.searchBg,
      glassTop: glassTop ?? this.glassTop,
      glassBottom: glassBottom ?? this.glassBottom,
      glassBorder: glassBorder ?? this.glassBorder,
      navActiveBg: navActiveBg ?? this.navActiveBg,
      segActive: segActive ?? this.segActive,
      ringTrack: ringTrack ?? this.ringTrack,
      green: green ?? this.green,
      danger: danger ?? this.danger,
      stage: stage ?? this.stage,
      avGoldA: avGoldA ?? this.avGoldA,
      avGoldB: avGoldB ?? this.avGoldB,
      avatarText: avatarText ?? this.avatarText,
      tileEar: tileEar ?? this.tileEar,
      tileBell: tileBell ?? this.tileBell,
      tileLock: tileLock ?? this.tileLock,
      tileType: tileType ?? this.tileType,
      tileHelp: tileHelp ?? this.tileHelp,
    );
  }

  @override
  LafzioColors lerp(ThemeExtension<LafzioColors>? other, double t) {
    if (other is! LafzioColors) return this;
    return LafzioColors(
      bg: Color.lerp(bg, other.bg, t)!,
      bgGrouped: Color.lerp(bgGrouped, other.bgGrouped, t)!,
      text: Color.lerp(text, other.text, t)!,
      sec: Color.lerp(sec, other.sec, t)!,
      secFaint: Color.lerp(secFaint, other.secFaint, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      outA: Color.lerp(outA, other.outA, t)!,
      outB: Color.lerp(outB, other.outB, t)!,
      bubbleIn: Color.lerp(bubbleIn, other.bubbleIn, t)!,
      groupBg: Color.lerp(groupBg, other.groupBg, t)!,
      card: Color.lerp(card, other.card, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      sep: Color.lerp(sep, other.sep, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      searchBg: Color.lerp(searchBg, other.searchBg, t)!,
      glassTop: Color.lerp(glassTop, other.glassTop, t)!,
      glassBottom: Color.lerp(glassBottom, other.glassBottom, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      navActiveBg: Color.lerp(navActiveBg, other.navActiveBg, t)!,
      segActive: Color.lerp(segActive, other.segActive, t)!,
      ringTrack: Color.lerp(ringTrack, other.ringTrack, t)!,
      green: Color.lerp(green, other.green, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      stage: Color.lerp(stage, other.stage, t)!,
      avGoldA: Color.lerp(avGoldA, other.avGoldA, t)!,
      avGoldB: Color.lerp(avGoldB, other.avGoldB, t)!,
      avatarText: Color.lerp(avatarText, other.avatarText, t)!,
      tileEar: Color.lerp(tileEar, other.tileEar, t)!,
      tileBell: Color.lerp(tileBell, other.tileBell, t)!,
      tileLock: Color.lerp(tileLock, other.tileLock, t)!,
      tileType: Color.lerp(tileType, other.tileType, t)!,
      tileHelp: Color.lerp(tileHelp, other.tileHelp, t)!,
    );
  }
}

extension LafzioThemeContext on BuildContext {
  LafzioColors get colors => Theme.of(this).extension<LafzioColors>()!;
}
