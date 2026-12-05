import 'package:flutter/material.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/glass_button.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../auth/auth_controller.dart';

/// Help & Support screen matching SRDS LFR-021 (Use Case #14).
class HelpScreen extends StatefulWidget {
  const HelpScreen({
    super.key,
    required this.auth,
  });

  final AuthController auth;

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final _ctrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final msg = _ctrl.text.trim();
    if (msg.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please describe your issue or question.')),
      );
      return;
    }

    if (!SupabaseService.isReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connect Supabase first to submit help requests online.'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await SupabaseService.client.from('help_requests').insert({
        'user_id': widget.auth.currentUser?.id,
        'message': msg,
      });
      if (!mounted) return;
      _ctrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Help request submitted.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not submit request: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bgGrouped,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassButton(
                icon: Icons.chevron_left_rounded,
                iconSize: 26,
                semanticLabel: 'Back',
                onTap: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 18),
              Text('Help & Support', style: AppTextStyles.onboardingTitle(c.text)),
              const SizedBox(height: 8),
              Text(
                'Send a complaint or help request to the Lafzio team.',
                style: AppTextStyles.body(c.sec),
              ),
              const SizedBox(height: 20),
              GroupedCard(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      controller: _ctrl,
                      maxLines: 5,
                      style: TextStyle(fontSize: 16, color: c.text),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Write your message here…',
                        hintStyle: TextStyle(color: c.sec),
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              PrimaryButton(
                label: 'Submit request',
                isLoading: _submitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
