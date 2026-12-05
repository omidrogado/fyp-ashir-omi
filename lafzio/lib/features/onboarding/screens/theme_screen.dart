import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/message_bubble.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/progress_steps.dart';

/// Theme picker screen matching `4. Choose a theme` ("Pick your look")
/// in `lafzio-onboarding.html`.
class ThemeScreen extends StatefulWidget {
  const ThemeScreen({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onContinue,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final VoidCallback onContinue;

  @override
  State<ThemeScreen> createState() => _ThemeScreenState();
}

class _ThemeScreenState extends State<ThemeScreen> {
  late ThemeMode _selected = widget.themeMode;

  void _select(ThemeMode mode) {
    setState(() => _selected = mode);
    widget.onThemeModeChanged(mode);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.05),
            radius: 1.25,
            colors: [c.accentSoft, c.bg],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const OnboardingTopBar(currentStep: 2, totalSteps: 5),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pick your look',
                        style: AppTextStyles.onboardingTitle(c.text),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap a theme and watch Lafzio change.',
                        style: AppTextStyles.body(c.sec),
                      ),
                      const SizedBox(height: 20),
                      // Live mini chat preview card
                      Container(
                        decoration: BoxDecoration(
                          color: c.bg,
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: c.sep),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 28,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            GlassContainer(
                              borderRadius: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  const AppAvatar(name: 'Sara', size: 36),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Sara',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: c.text,
                                          ),
                                        ),
                                        Text(
                                          'online',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: c.sec,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.videocam_outlined,
                                    color: c.accent,
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const MessageBubble(
                                    text: 'Hey! Did you get my sign?',
                                    isMine: false,
                                  ),
                                  const SizedBox(height: 8),
                                  const MessageBubble(
                                    text: 'Yes, it looked great',
                                    isMine: true,
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      _SignLetterBox(letter: 'H', c: c),
                                      const SizedBox(width: 6),
                                      _SignLetterBox(letter: 'I', c: c),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  const MessageBubble(
                                    text: 'Call me in 5',
                                    isMine: true,
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      height: 38,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.searchBg,
                                        borderRadius: BorderRadius.circular(19),
                                      ),
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        'Message',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: c.sec,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: c.accent,
                                    ),
                                    child: Icon(
                                      Icons.arrow_upward_rounded,
                                      size: 18,
                                      color: c.onAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      // Segmented theme control
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: c.searchBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            for (final item in [
                              (mode: ThemeMode.light, label: 'Light'),
                              (mode: ThemeMode.dark, label: 'Dark'),
                              (mode: ThemeMode.system, label: 'Auto'),
                            ])
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _select(item.mode),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    height: 38,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(11),
                                      color: _selected == item.mode
                                          ? c.segActive
                                          : Colors.transparent,
                                      boxShadow: _selected == item.mode
                                          ? [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withValues(alpha: 0.14),
                                                blurRadius: 3,
                                                offset: const Offset(0, 1),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      item.label,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: _selected == item.mode
                                            ? c.text
                                            : c.sec,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: Text(
                          'Auto follows your phone’s setting.',
                          style: TextStyle(fontSize: 13, color: c.sec),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: PrimaryButton(
                  label: 'Continue',
                  onPressed: widget.onContinue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SignLetterBox extends StatelessWidget {
  const _SignLetterBox({required this.letter, required this.c});

  final String letter;
  final LafzioColors c;

  @override
  Widget build(BuildContext context) {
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
