import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'glass_button.dart';

/// Shared onboarding header row (back glass button + segmented progress bar).
class OnboardingTopBar extends StatelessWidget {
  const OnboardingTopBar({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    this.onBack,
  });

  final int currentStep;
  final int totalSteps;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          GlassButton(
            icon: Icons.chevron_left_rounded,
            iconSize: 26,
            semanticLabel: 'Back',
            onTap: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 14),
          Expanded(child: ProgressSteps(current: currentStep, total: totalSteps)),
          const SizedBox(width: 58),
        ],
      ),
    );
  }
}

/// Segmented onboarding progress bar matching `.prog` in `lafzio-onboarding.html`.
class ProgressSteps extends StatelessWidget {
  const ProgressSteps({
    super.key,
    required this.current,
    required this.total,
  });

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: List.generate(total, (index) {
        final active = index < current;
        return Expanded(
          child: Container(
            height: 4,
            margin: EdgeInsets.only(right: index == total - 1 ? 0 : 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: active ? c.accent : c.ringTrack,
            ),
          ),
        );
      }),
    );
  }
}
