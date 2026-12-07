import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_avatar.dart';
import '../models/chat_preview.dart';

/// Single chat row matching the list items in `Chats` from `lafzio-ui.html`.
class ChatTile extends StatelessWidget {
  const ChatTile({
    super.key,
    required this.chat,
    required this.onTap,
  });

  final ChatPreview chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasUnread = chat.unreadCount > 0;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(left: 18),
        child: Row(
          children: [
            AppAvatar(
              name: chat.peerName,
              size: 52,
              paletteIndex: chat.paletteIndex,
              avatarUrl: chat.peerAvatarUrl,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                height: 76,
                padding: const EdgeInsets.only(right: 18),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: c.sep, width: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            chat.peerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight:
                                  hasUnread ? FontWeight.w700 : FontWeight.w600,
                              color: c.text,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 14,
                                color: c.sec,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  chat.lastMessage.isEmpty
                                      ? 'Tap to start chatting'
                                      : chat.lastMessage,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: c.sec,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          DateFormatter.chatTime(chat.updatedAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: hasUnread ? c.accent : c.sec,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (hasUnread)
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: c.accent,
                            ),
                          )
                        else
                          const SizedBox(height: 10),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
