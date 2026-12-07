import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/services/display_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_button.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/grouped_card.dart';

/// Theme & Display screen matching `Lafzio: Theme & Display` HTML redesign.
class ThemeDisplayScreen extends StatelessWidget {
  const ThemeDisplayScreen({
    super.key,
    required this.displaySettings,
  });

  final DisplaySettings displaySettings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: displaySettings,
      builder: (context, _) {
        final c = context.colors;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final topGlow = Color.alphaBlend(c.accentSoft, c.bg);

        return Scaffold(
          backgroundColor: c.bg,
          body: AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            decoration: BoxDecoration(
              color: c.bg,
              gradient: RadialGradient(
                center: const Alignment(0, -1.06),
                radius: 1.05,
                stops: const [0.0, 0.72],
                colors: [topGlow, c.bg],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 12, 0, 56),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: GlassButton(
                        icon: Icons.chevron_left_rounded,
                        iconSize: 26,
                        semanticLabel: 'Back',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 16, 28, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Theme & Display',
                          style: AppTextStyles.onboardingTitle(c.text),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Pick a theme and see it change right away.',
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.4,
                            color: c.sec,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Live preview card (updates immediately on theme & slider changes)
                  Container(
                    margin: const EdgeInsets.fromLTRB(20, 26, 20, 0),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: c.sep),
                      boxShadow: [
                        BoxShadow(
                          color: isDark
                              ? Colors.black.withValues(alpha: 0.55)
                              : const Color(0xFF142850).withValues(alpha: 0.18),
                          blurRadius: 36,
                          offset: const Offset(0, 16),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GlassContainer(
                          borderRadius: 0,
                          borderColor: Colors.transparent,
                          borderWidth: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              const AppAvatar(
                                name: 'Sara',
                                size: 32,
                                paletteIndex: 0,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Sara',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: c.text,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.videocam_outlined,
                                size: 20,
                                color: c.accent,
                              ),
                            ],
                          ),
                        ),
                        Divider(height: 0.5, thickness: 0.5, color: c.sep),
                        MediaQuery(
                          // Scale preview bubbles explicitly by `textScale` without double-scaling
                          data: MediaQuery.of(context).copyWith(
                            textScaler: TextScaler.noScaling,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.bubbleIn,
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(20),
                                        topRight: Radius.circular(20),
                                        bottomRight: Radius.circular(20),
                                        bottomLeft: Radius.circular(6),
                                      ),
                                    ),
                                    child: Text(
                                      'Hey! Did you get my sign?',
                                      style: TextStyle(
                                        fontSize: 14 * displaySettings.textScale,
                                        height: 1.3,
                                        color: c.text,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [c.outA, c.outB],
                                      ),
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(20),
                                        topRight: Radius.circular(20),
                                        bottomLeft: Radius.circular(20),
                                        bottomRight: Radius.circular(6),
                                      ),
                                    ),
                                    child: Text(
                                      'Yes, it looked great',
                                      style: TextStyle(
                                        fontSize: 14 * displaySettings.textScale,
                                        height: 1.3,
                                        color: c.onAccent,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                const Row(
                                  children: [
                                    _SignKeyTile(letter: 'H'),
                                    SizedBox(width: 5),
                                    _SignKeyTile(letter: 'I'),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const _SectionLabel('THEME'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: GroupedCard(
                      dividerIndent: 60,
                      children: [
                        for (final opt in const [
                          (
                            mode: ThemeMode.light,
                            title: 'Light',
                            subtitle: 'Bright and clear',
                            icon: Icons.wb_sunny_outlined,
                          ),
                          (
                            mode: ThemeMode.dark,
                            title: 'Dark',
                            subtitle: 'Easy on the eyes',
                            icon: Icons.dark_mode_outlined,
                          ),
                          (
                            mode: ThemeMode.system,
                            title: 'Auto (System)',
                            subtitle: 'Matches your phone',
                            icon: Icons.brightness_auto_outlined,
                          ),
                        ])
                          _ThemeOptionRow(
                            icon: opt.icon,
                            tileColor: c.accent,
                            title: opt.title,
                            subtitle: opt.subtitle,
                            selected: displaySettings.themeMode == opt.mode,
                            onTap: () => displaySettings.setThemeMode(opt.mode),
                          ),
                      ],
                    ),
                  ),

                  const _SectionLabel('DISPLAY'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: GroupedCard(
                      dividerIndent: 60,
                      children: [
                        // Text size slider row
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Text size',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: c.text,
                                    ),
                                  ),
                                  Text(
                                    displaySettings.textScaleLabel,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: c.sec,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Text(
                                    'A',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: c.text,
                                    ),
                                  ),
                                  Expanded(
                                    child: SliderTheme(
                                      data: SliderTheme.of(context).copyWith(
                                        trackHeight: 4,
                                        activeTrackColor: c.accent,
                                        inactiveTrackColor: c.ringTrack,
                                        thumbColor: Colors.white,
                                        overlayShape:
                                            SliderComponentShape.noOverlay,
                                      ),
                                      child: Slider(
                                        value: displaySettings.textScale,
                                        min: 0.9,
                                        max: 1.3,
                                        divisions: 8,
                                        onChanged: displaySettings.setTextScale,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'A',
                                    style: TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w600,
                                      color: c.text,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        _DisplayToggleRow(
                          icon: Icons.keyboard_outlined,
                          tileColor: c.tileType,
                          title: 'Sign hints on keyboard',
                          subtitle: 'Show a tiny sign on each key',
                          value: displaySettings.signHints,
                          onChanged: displaySettings.setSignHints,
                        ),
                        _DisplayToggleRow(
                          icon: Icons.show_chart_rounded,
                          tileColor: c.tileBell,
                          title: 'Reduce motion',
                          subtitle: 'Fewer animations',
                          value: displaySettings.reduceMotion,
                          onChanged: displaySettings.setReduceMotion,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 32, 28, 12),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.25,
          color: context.colors.sec,
        ),
      ),
    );
  }
}

class _SignKeyTile extends StatelessWidget {
  const _SignKeyTile({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 28,
      height: 34,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.sep, width: 0.5),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: c.accent,
        ),
      ),
    );
  }
}

class _ThemeOptionRow extends StatelessWidget {
  const _ThemeOptionRow({
    required this.icon,
    required this.tileColor,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final Color tileColor;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 74,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: tileColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 18, color: c.onAccent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13, color: c.sec),
                    ),
                  ],
                ),
              ),
              AnimatedScale(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                scale: selected ? 1.0 : 0.5,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: selected ? 1.0 : 0.0,
                  child: Icon(Icons.check_rounded, size: 22, color: c.accent),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DisplayToggleRow extends StatelessWidget {
  const _DisplayToggleRow({
    required this.icon,
    required this.tileColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color tileColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 74,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: tileColor,
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 18, color: c.onAccent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 13, color: c.sec),
                  ),
                ],
              ),
            ),
            CupertinoSwitch(
              value: value,
              activeTrackColor: c.accent,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}
