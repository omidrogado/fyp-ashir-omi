import 'package:flutter/material.dart';
import '../../../core/widgets/app_chip.dart';

/// Quick reply chips above the message input matching `Conversation` in `lafzio-ui.html`.
class QuickReplies extends StatelessWidget {
  const QuickReplies({
    super.key,
    required this.onSelect,
  });

  final ValueChanged<String> onSelect;

  static const _replies = ['Thank you', 'On my way', 'Yes', 'Call me'];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _replies.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => AppChip(
          label: _replies[i],
          onTap: () => onSelect(_replies[i]),
        ),
      ),
    );
  }
}
