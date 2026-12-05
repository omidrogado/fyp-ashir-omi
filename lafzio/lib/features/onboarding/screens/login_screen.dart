import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/glass_button.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../auth/auth_controller.dart';

/// SRDS LFR-002 Login screen (Phone Number + Password) styled in the HTML design language.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.auth,
    required this.onSuccess,
    required this.onCreateAccount,
  });

  final AuthController auth;
  final VoidCallback onSuccess;
  final VoidCallback onCreateAccount;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneCtrl = TextEditingController(text: '+92 ');
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final phone = _phoneCtrl.text.trim();
    final pass = _passwordCtrl.text;
    if (phone.length < 7 || pass.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid phone number and 6+ character password.'),
        ),
      );
      return;
    }

    final ok = await widget.auth.login(phone: phone, password: pass);
    if (!mounted) return;
    if (ok) {
      widget.onSuccess();
    } else if (widget.auth.error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.auth.error!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListenableBuilder(
      listenable: widget.auth,
      builder: (context, _) => Scaffold(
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
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GlassButton(
                          icon: Icons.chevron_left_rounded,
                          iconSize: 26,
                          semanticLabel: 'Back',
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(height: 20),
                        GlassContainer(
                          width: 64,
                          height: 64,
                          borderRadius: 20,
                          child: Center(
                            child: Icon(Icons.lock_open_rounded,
                                size: 28, color: c.accent),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text('Welcome back',
                            style: AppTextStyles.onboardingTitle(c.text)),
                        const SizedBox(height: 8),
                        Text(
                          'Sign in with your registered phone number and password.',
                          style: AppTextStyles.body(c.sec),
                        ),
                        const SizedBox(height: 26),
                        GroupedCard(
                          borderColor: c.accent,
                          borderWidth: 1.5,
                          dividerIndent: 16,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 4),
                              child: TextField(
                                controller: _phoneCtrl,
                                keyboardType: TextInputType.phone,
                                style: TextStyle(fontSize: 17, color: c.text),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  labelText: 'Phone number',
                                  labelStyle: TextStyle(color: c.sec),
                                  hintText: '+92 300 1234567',
                                  hintStyle: TextStyle(color: c.secFaint),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 4),
                              child: TextField(
                                controller: _passwordCtrl,
                                obscureText: _obscure,
                                style: TextStyle(fontSize: 17, color: c.text),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  labelText: 'Password',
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
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    children: [
                      PrimaryButton(
                        label: 'Sign in',
                        isLoading: widget.auth.isLoading,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: GestureDetector(
                          onTap: widget.onCreateAccount,
                          child: Text(
                            'Create a new account',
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
      ),
    );
  }
}
