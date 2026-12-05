import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../../core/widgets/lafzi_mascot.dart';
import '../../../core/widgets/primary_button.dart';

/// Welcome screen matching `1. Get started` in `lafzio-onboarding.html`.
class GetStartedScreen extends StatelessWidget {
  const GetStartedScreen({
    super.key,
    required this.onGetStarted,
    required this.onAlreadyHaveAccount,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onAlreadyHaveAccount;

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
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 210,
                            height: 210,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: c.glassBorder),
                            ),
                          ),
                          const LafziMascot(size: 146),
                          Positioned(
                            right: -12,
                            top: 6,
                            child: GlassContainer(
                              borderRadius: 20,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: Text(
                                'Hi, I’m Lafzi!',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: c.text,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppConstants.appName,
                        style: AppTextStyles.largeTitle(c.text)
                            .copyWith(fontSize: 42),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          'Chat, call and sign with anyone, in the way that suits you.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.body(c.sec).copyWith(fontSize: 17),
                        ),
                      ),
                      const SizedBox(height: 24),
                      GroupedCard(
                        children: [
                          GroupedRow(
                            icon: Icons.chat_bubble_outline_rounded,
                            tileColor: c.accent,
                            title: 'Message anyone',
                            subtitle: 'Real-time text chat with offline history',
                          ),
                          GroupedRow(
                            icon: Icons.hearing_disabled_rounded,
                            tileColor: c.tileEar,
                            title: 'Danger sound alerts',
                            subtitle: 'On-device siren, alarm & horn detection',
                          ),
                          GroupedRow(
                            icon: Icons.videocam_outlined,
                            tileColor: c.tileBell,
                            title: 'Video calls',
                            subtitle:
                                'Clear 1-to-1 calling with live safety alerts',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  children: [
                    PrimaryButton(
                      label: 'Get started',
                      onPressed: onGetStarted,
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: onAlreadyHaveAccount,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'I already have an account',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
