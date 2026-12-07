import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_chip.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/progress_steps.dart';
import '../../auth/auth_controller.dart';

/// Profile photo & display name screen matching `6. Name and photo`.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.auth,
    required this.onContinue,
  });

  final AuthController auth;
  final VoidCallback onContinue;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _nameCtrl;
  final _picker = ImagePicker();
  String? _photoPath;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.auth.draftName);
    _photoPath = widget.auth.draftPhotoPath;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 256,
      maxHeight: 256,
      imageQuality: 65,
    );
    if (file != null && mounted) {
      setState(() => _photoPath = file.path);
    }
  }

  void _finish({bool skipPhoto = false}) {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your display name.')),
      );
      return;
    }
    widget.auth
      ..draftName = name
      ..draftPhotoPath = skipPhoto ? null : _photoPath;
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
              const OnboardingTopBar(currentStep: 4, totalSteps: 5),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your profile',
                          style: AppTextStyles.onboardingTitle(c.text)),
                      const SizedBox(height: 8),
                      Text(
                        'This is how friends will see you.',
                        style: AppTextStyles.body(c.sec),
                      ),
                      const SizedBox(height: 24),
                      Center(
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: SweepGradient(
                                  colors: [
                                    Color(0xFF5BE0FF),
                                    Color(0xFF0A6CF5),
                                    Color(0xFF7B5CD6),
                                    Color(0xFF5BE0FF),
                                  ],
                                ),
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: c.bg,
                                ),
                                child: _photoPath != null
                                    ? ClipOval(
                                        child: Image.file(
                                          File(_photoPath!),
                                          width: 118,
                                          height: 118,
                                          fit: BoxFit.cover,
                                        ),
                                      )
                                    : AppAvatar(
                                        name: _nameCtrl.text.isEmpty
                                            ? 'U'
                                            : _nameCtrl.text,
                                        size: 118,
                                      ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppChip(
                                  label: 'Take photo',
                                  icon: Icons.camera_alt_outlined,
                                  onTap: () => _pick(ImageSource.camera),
                                ),
                                const SizedBox(width: 10),
                                AppChip(
                                  label: 'Gallery',
                                  icon: Icons.photo_outlined,
                                  onTap: () => _pick(ImageSource.gallery),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      GroupedCard(
                        borderColor: c.accent,
                        borderWidth: 1.5,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            child: TextField(
                              controller: _nameCtrl,
                              onChanged: (_) => setState(() {}),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: c.text,
                              ),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                hintText: 'Your name',
                                hintStyle: TextStyle(color: c.sec),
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
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  children: [
                    PrimaryButton(
                      label: 'Continue',
                      onPressed: () => _finish(),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: GestureDetector(
                        onTap: () => _finish(skipPhoto: true),
                        child: Text(
                          'Skip photo for now',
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
