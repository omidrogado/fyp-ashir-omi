import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/progress_steps.dart';
import '../../auth/auth_controller.dart';

/// SRDS LFR-001 account credentials step (Name, Username, Phone, Password)
/// styled after `2. Phone number` in `lafzio-onboarding.html`.
class PhoneScreen extends StatefulWidget {
  const PhoneScreen({
    super.key,
    required this.auth,
    required this.onContinue,
  });

  final AuthController auth;
  final VoidCallback onContinue;

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _passwordCtrl;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.auth.draftName);
    _usernameCtrl = TextEditingController(text: widget.auth.draftUsername);
    _phoneCtrl = TextEditingController(text: widget.auth.draftPhone);
    _passwordCtrl = TextEditingController(text: widget.auth.draftPassword);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _next() {
    final name = _nameCtrl.text.trim();
    final username = _usernameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final pass = _passwordCtrl.text;

    if (name.isEmpty || username.length < 3 || phone.length < 7 || pass.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter your name, username (3+ chars), valid phone, and password (6+ chars).',
          ),
        ),
      );
      return;
    }

    widget.auth
      ..draftName = name
      ..draftUsername = username.toLowerCase()
      ..draftPhone = phone
      ..draftPassword = pass;
    widget.onContinue();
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
              const OnboardingTopBar(currentStep: 1, totalSteps: 4),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GlassContainer(
                        width: 64,
                        height: 64,
                        borderRadius: 20,
                        child: Center(
                          child: Icon(
                            Icons.smartphone_rounded,
                            size: 28,
                            color: c.accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Create your account',
                        style: AppTextStyles.onboardingTitle(c.text),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Enter your details and phone number so friends can find and message you.',
                        style: AppTextStyles.body(c.sec),
                      ),
                      const SizedBox(height: 22),
                      GroupedCard(
                        borderColor: c.accent,
                        borderWidth: 1.5,
                        children: [
                          _FieldRow(
                            controller: _nameCtrl,
                            label: 'Full name',
                            hint: 'Ashir',
                          ),
                          _FieldRow(
                            controller: _usernameCtrl,
                            label: 'Username',
                            hint: 'ashir_01',
                          ),
                          _FieldRow(
                            controller: _phoneCtrl,
                            label: 'Phone number (Pakistan +92)',
                            hint: '+92 300 1234567',
                            keyboardType: TextInputType.phone,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            child: TextField(
                              controller: _passwordCtrl,
                              obscureText: _obscure,
                              style: TextStyle(fontSize: 16, color: c.text),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                labelText: 'Password (min 6 characters)',
                                labelStyle: TextStyle(color: c.sec),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: c.sec,
                                  ),
                                  onPressed: () =>
                                      setState(() => _obscure = !_obscure),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'Your credentials are stored securely via Supabase Authentication.',
                          style: TextStyle(fontSize: 13, color: c.sec),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: PrimaryButton(label: 'Continue', onPressed: _next),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({
    required this.controller,
    required this.label,
    required this.hint,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: TextStyle(fontSize: 16, color: c.text),
        decoration: InputDecoration(
          border: InputBorder.none,
          labelText: label,
          hintText: hint,
          labelStyle: TextStyle(color: c.sec),
        ),
      ),
    );
  }
}
