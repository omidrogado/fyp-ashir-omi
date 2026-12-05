import 'package:flutter/material.dart';
import '../../../core/widgets/phase_placeholder.dart';

class TranslateScreen extends StatelessWidget {
  const TranslateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PhasePlaceholder(
      title: 'Translate',
      subtitle:
          '3D signing avatars, speech-to-sign, and live face-to-face mode will be added after the 30% milestone.',
      icon: Icons.view_in_ar_outlined,
      features: [
        'Speech-to-Sign 3D PSL avatars',
        'ASL A–Z fingerspelling fallback',
        'Bidirectional face-to-face mode',
      ],
    );
  }
}
