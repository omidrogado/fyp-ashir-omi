import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/glass_button.dart';
import '../../../core/widgets/lafzi_mascot.dart';
import '../../../core/widgets/primary_button.dart';
import '../../auth/auth_controller.dart';

/// Redesigned Sign In screen matching `Lafzio: Sign in` HTML:
/// gradient hero with concentric rings, peeking Lafzi mascot that closes eyes
/// when the obscured password field is focused, and rounded bottom sheet.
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
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _phoneFocus = FocusNode();
  final _pwFocus = FocusNode();
  bool _obscure = true;

  bool get _isShy => _pwFocus.hasFocus && _obscure;

  @override
  void initState() {
    super.initState();
    _phoneFocus.addListener(_onFocusChange);
    _pwFocus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _phoneFocus.removeListener(_onFocusChange);
    _pwFocus.removeListener(_onFocusChange);
    _phoneFocus.dispose();
    _pwFocus.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  String _normalizePkPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('92')) return '+$digits';
    final local = digits.startsWith('0') ? digits.substring(1) : digits;
    return '+92$local';
  }

  Future<void> _submit() async {
    final phone = _normalizePkPhone(_phoneCtrl.text);
    final pass = _passwordCtrl.text;
    if (phone.length < 11 || pass.length < 6) {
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
      builder: (context, _) {
        final heroTop = Color.lerp(c.bg, c.accent, 0.34)!;
        final heroMid = Color.lerp(c.bg, c.accent, 0.12)!;

        return Scaffold(
          backgroundColor: c.bg,
          body: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0.0, 0.45, 0.85],
                        colors: [heroTop, heroMid, c.bg],
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Stack(
                        children: [
                          // Concentric decorative rings + sparkles behind Lafzi
                          Positioned(
                            right: -65,
                            top: 70,
                            child: _HeroRings(accent: c.accent),
                          ),
                          Positioned(
                            left: 56,
                            top: 105,
                            child: _Sparkle(size: 16, opacity: 0.6, color: c.accent),
                          ),
                          Positioned(
                            right: 52,
                            top: 86,
                            child: _Sparkle(size: 12, opacity: 0.5, color: c.accent),
                          ),
                          Positioned(
                            left: 116,
                            top: 196,
                            child: _Sparkle(size: 18, opacity: 0.55, color: c.accent),
                          ),

                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: GlassButton(
                                    icon: Icons.chevron_left_rounded,
                                    iconSize: 26,
                                    semanticLabel: 'Back',
                                    onTap: () => Navigator.of(context).maybePop(),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 186),
                              // Rounded bottom sheet
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: c.bg,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(34),
                                    ),
                                    border: Border(
                                      top: BorderSide(color: c.glassBorder),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF0A3CA0)
                                            .withValues(alpha: 0.22),
                                        blurRadius: 40,
                                        offset: const Offset(0, -14),
                                      ),
                                    ],
                                  ),
                                  padding:
                                      const EdgeInsets.fromLTRB(20, 46, 20, 28),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Welcome back',
                                        style: AppTextStyles.onboardingTitle(
                                          c.text,
                                        ).copyWith(fontSize: 31),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Sign in to pick up your chats.',
                                        style: AppTextStyles.body(c.sec),
                                      ),
                                      const SizedBox(height: 22),
                                      _SignInField(
                                        focused: _phoneFocus.hasFocus,
                                        leading: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'PK +92',
                                              style: TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w600,
                                                color: c.text,
                                              ),
                                            ),
                                            Container(
                                              height: 28,
                                              width: 0.7,
                                              margin: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                              ),
                                              color: c.sep,
                                            ),
                                          ],
                                        ),
                                        label: 'Phone number',
                                        child: TextField(
                                          controller: _phoneCtrl,
                                          focusNode: _phoneFocus,
                                          keyboardType: TextInputType.phone,
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w500,
                                            color: c.text,
                                          ),
                                          decoration: InputDecoration(
                                            isCollapsed: true,
                                            border: InputBorder.none,
                                            hintText: '300 1234567',
                                            hintStyle:
                                                TextStyle(color: c.secFaint),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      _SignInField(
                                        focused: _pwFocus.hasFocus,
                                        label: 'Password',
                                        trailing: IconButton(
                                          icon: Icon(
                                            _obscure
                                                ? Icons.visibility_off_outlined
                                                : Icons.visibility_outlined,
                                            color: c.sec,
                                          ),
                                          onPressed: () => setState(
                                            () => _obscure = !_obscure,
                                          ),
                                        ),
                                        child: TextField(
                                          controller: _passwordCtrl,
                                          focusNode: _pwFocus,
                                          obscureText: _obscure,
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w500,
                                            color: c.text,
                                          ),
                                          decoration: InputDecoration(
                                            isCollapsed: true,
                                            border: InputBorder.none,
                                            hintText: '••••••••',
                                            hintStyle:
                                                TextStyle(color: c.secFaint),
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      const SizedBox(height: 24),
                                      PrimaryButton(
                                        label: 'Sign in',
                                        isLoading: widget.auth.isLoading,
                                        onPressed: _submit,
                                      ),
                                      const SizedBox(height: 16),
                                      Center(
                                        child: GestureDetector(
                                          onTap: widget.onCreateAccount,
                                          child: Text.rich(
                                            TextSpan(
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              children: [
                                                TextSpan(
                                                  text: 'New to Lafzio? ',
                                                  style: TextStyle(
                                                    color: c.sec,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: 'Create an account',
                                                  style: TextStyle(
                                                    color: c.accent,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),

                          // Peeking Lafzi mascot overlapping top of bottom sheet
                          Positioned(
                            right: 26,
                            top: 132,
                            child: IgnorePointer(
                              child: LafziMascot(
                                size: 150,
                                closeEyes: _isShy,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SignInField extends StatelessWidget {
  const _SignInField({
    required this.focused,
    required this.label,
    required this.child,
    this.leading,
    this.trailing,
  });

  final bool focused;
  final String label;
  final Widget child;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      constraints: const BoxConstraints(minHeight: 66),
      padding: EdgeInsets.fromLTRB(18, 8, trailing != null ? 6 : 16, 8),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: focused ? c.accent : c.sep,
          width: focused ? 1.4 : 0.6,
        ),
        boxShadow: focused
            ? [
                BoxShadow(
                  color: c.accentSoft,
                  blurRadius: 0,
                  spreadRadius: 4,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          if (leading != null) leading!,
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    color: c.sec,
                  ),
                ),
                const SizedBox(height: 2),
                child,
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _HeroRings extends StatelessWidget {
  const _HeroRings({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 340,
      height: 340,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (final ring in [
            (size: 210.0, opacity: 0.30),
            (size: 275.0, opacity: 0.18),
            (size: 340.0, opacity: 0.10),
          ])
            Container(
              width: ring.size,
              height: ring.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: accent.withValues(alpha: ring.opacity),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Sparkle extends StatelessWidget {
  const _Sparkle({
    required this.size,
    required this.opacity,
    required this.color,
  });

  final double size;
  final double opacity;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.auto_awesome,
      size: size,
      color: color.withValues(alpha: opacity),
    );
  }
}
