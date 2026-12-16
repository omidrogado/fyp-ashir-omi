import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glass_container.dart';

/// Glass pill text composer matching `.g.row` input bar in `lafzio-ui.html`.
/// 30% scope: text chat only (no voice recording / sign camera).
class MessageInput extends StatelessWidget {
  const MessageInput({
    super.key,
    required this.controller,
    required this.onSend,
    this.onAttachTap,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback? onAttachTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: GlassContainer(
              height: 54,
              borderRadius: 27,
              padding: const EdgeInsets.only(left: 16, right: 6),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => onSend(),
                      style: TextStyle(fontSize: 16, color: c.text),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Message',
                        hintStyle: TextStyle(fontSize: 16, color: c.sec),
                      ),
                    ),
                  ),
                  if (onAttachTap != null)
                    IconButton(
                      onPressed: onAttachTap,
                      tooltip: 'Attach media or document',
                      icon: Transform.rotate(
                        angle: -0.5,
                        child: Icon(
                          Icons.attach_file_rounded,
                          size: 22,
                          color: c.sec,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onSend,
            child: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.accent,
              ),
              child: Icon(
                Icons.arrow_upward_rounded,
                size: 22,
                color: c.onAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
