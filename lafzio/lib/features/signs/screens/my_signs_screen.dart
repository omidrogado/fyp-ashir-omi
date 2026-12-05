import 'package:flutter/material.dart';
import '../../../core/widgets/phase_placeholder.dart';

class MySignsScreen extends StatelessWidget {
  const MySignsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PhasePlaceholder(
      title: 'Signs',
      subtitle:
          'Custom sign recording and personal PSL dictionary will be added after the 30% milestone.',
      icon: Icons.pan_tool_outlined,
      features: [
        '3–5 sample custom sign recording',
        'MediaPipe hand landmark matching',
        'Look-alike conflict detection',
      ],
    );
  }
}
