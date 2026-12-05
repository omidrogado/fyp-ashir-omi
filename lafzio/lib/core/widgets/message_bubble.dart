import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Chat message bubble matching `.b.in` and `.b.ou` from `lafzio-ui.html`.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.text,
    required this.isMine,
    this.timeLabel,
    this.statusLabel,
  });

  final String text;
  final bool isMine;
  final String? timeLabel;
  final String? statusLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment:
            isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 276),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: isMine ? null : c.bubbleIn,
              gradient: isMine
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [c.outA, c.outB],
                    )
                  : null,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(20),
                topRight: const Radius.circular(20),
                bottomLeft: Radius.circular(isMine ? 20 : 6),
                bottomRight: Radius.circular(isMine ? 6 : 20),
              ),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 16,
                height: 1.3,
                color: isMine ? c.onAccent : c.text,
              ),
            ),
          ),
          if (statusLabel != null || timeLabel != null)
            Padding(
              padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
              child: Text(
                [if (timeLabel != null) timeLabel, if (statusLabel != null) statusLabel]
                    .join(' · '),
                style: TextStyle(fontSize: 11, color: c.sec),
              ),
            ),
        ],
      ),
    );
  }
}
