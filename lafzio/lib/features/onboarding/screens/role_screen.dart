import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/progress_steps.dart';
import '../../auth/auth_controller.dart';
import '../../auth/auth_repository.dart';
import '../widgets/role_card.dart';

/// Role selection screen matching `5. How do you communicate?`.
class RoleScreen extends StatefulWidget {
  const RoleScreen({
    super.key,
    required this.auth,
    required this.onContinue,
  });

  final AuthController auth;
  final VoidCallback onContinue;

  @override
  State<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends State<RoleScreen> {
  late UserRole _selected = widget.auth.draftRole;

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
              const OnboardingTopBar(currentStep: 2, totalSteps: 4),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'How do you communicate?',
                        style: AppTextStyles.onboardingTitle(c.text),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'We’ll set up the right tools for you. Both can chat and call each other.',
                        style: AppTextStyles.body(c.sec),
                      ),
                      const SizedBox(height: 22),
                      RoleCard(
                        title: 'I’m deaf or mute',
                        subtitle: 'I sign or type',
                        description:
                            'Visual & haptic alerts for messages, calls and danger sounds, plus sign tools in later phases.',
                        icon: Icons.pan_tool_outlined,
                        tileColor: c.tileEar,
                        selected: _selected == UserRole.deaf,
                        onTap: () => setState(() => _selected = UserRole.deaf),
                      ),
                      const SizedBox(height: 14),
                      RoleCard(
                        title: 'I hear and speak',
                        subtitle: 'I talk or type',
                        description:
                            'Chat and video call with deaf friends seamlessly using text and live communication.',
                        icon: Icons.mic_none_rounded,
                        tileColor: c.accent,
                        selected: _selected == UserRole.hearing,
                        onTap: () => setState(() => _selected = UserRole.hearing),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: PrimaryButton(
                  label: 'Continue',
                  onPressed: () {
                    widget.auth.draftRole = _selected;
                    widget.onContinue();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
