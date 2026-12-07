import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_button.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/message_bubble.dart';
import '../../auth/auth_controller.dart';
import '../../chats/models/chat_preview.dart';
import '../conversation_repository.dart';
import '../models/message.dart';
import '../widgets/message_input.dart';
import '../widgets/quick_replies.dart';

/// 1-to-1 text conversation screen matching `Conversation` in `lafzio-ui.html`.
class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.chat,
    required this.auth,
    required this.repo,
    required this.onStartVideoCall,
  });

  final ChatPreview chat;
  final AuthController auth;
  final ConversationRepository repo;
  final VoidCallback onStartVideoCall;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  List<ChatMessage> _messages = [];
  StreamSubscription<List<Map<String, dynamic>>>? _sub;

  String get _myId => widget.auth.currentUser?.id ?? 'me';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final cached = await widget.repo.loadCachedMessages(widget.chat.chatId);
    if (mounted) {
      setState(() => _messages = cached);
      _scrollToBottom();
    }

    try {
      final synced = await widget.repo.syncRemoteMessages(widget.chat.chatId);
      await widget.repo.markIncomingRead(
        chatId: widget.chat.chatId,
        myUserId: _myId,
      );
      if (mounted) {
        setState(() => _messages = synced);
        _scrollToBottom();
      }
    } catch (_) {
      // Offline cache already shown
    }

    _sub = widget.repo.subscribeToMessages(
      chatId: widget.chat.chatId,
      onMessage: (msg) {
        if (!mounted) return;
        setState(() {
          final idx = _messages.indexWhere((m) => m.id == msg.id);
          if (idx >= 0) {
            _messages[idx] = msg;
          } else {
            _messages.add(msg);
          }
        });
        if (msg.senderId != _myId && msg.status != MessageStatus.read) {
          widget.repo.markIncomingRead(
            chatId: widget.chat.chatId,
            myUserId: _myId,
          );
        }
        _scrollToBottom();
      },
    );
  }

  Future<void> _send([String? quickText]) async {
    final text = (quickText ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    if (quickText == null) _inputCtrl.clear();

    final msg = await widget.repo.sendText(
      chat: widget.chat,
      senderId: _myId,
      text: text,
    );
    if (!mounted) return;
    setState(() {
      if (!_messages.any((m) => m.id == msg.id)) {
        _messages.add(msg);
      }
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar matching `Conversation` header in HTML
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GlassButton(
                    icon: Icons.chevron_left_rounded,
                    iconSize: 26,
                    semanticLabel: 'Back',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Column(
                    children: [
                      AppAvatar(
                        name: widget.chat.peerName,
                        size: 34,
                        paletteIndex: widget.chat.paletteIndex,
                        avatarUrl: widget.chat.peerAvatarUrl,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.chat.peerName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.text,
                        ),
                      ),
                    ],
                  ),
                  GlassContainer(
                    height: 44,
                    borderRadius: 22,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: IconButton(
                      icon: Icon(Icons.videocam_outlined, color: c.text),
                      tooltip: 'Video call',
                      onPressed: widget.onStartVideoCall,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _messages.isEmpty
                  ? Center(
                      child: Text(
                        'Say hello to ${widget.chat.peerName}',
                        style: TextStyle(fontSize: 15, color: c.sec),
                      ),
                    )
                  : ListView.separated(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                      itemCount: _messages.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final msg = _messages[i];
                        final isMine = msg.senderId == _myId;
                        return MessageBubble(
                          text: msg.text,
                          isMine: isMine,
                          timeLabel: DateFormatter.chatTime(msg.createdAt),
                          statusLabel: isMine ? _statusText(msg) : null,
                        );
                      },
                    ),
            ),
            QuickReplies(onSelect: (reply) => _send(reply)),
            const SizedBox(height: 6),
            MessageInput(controller: _inputCtrl, onSend: _send),
          ],
        ),
      ),
    );
  }

  String _statusText(ChatMessage msg) => switch (msg.status) {
        MessageStatus.sending => 'Sending',
        MessageStatus.sent => 'Sent',
        MessageStatus.delivered => 'Delivered',
        MessageStatus.read => msg.readAt != null
            ? 'Read at ${DateFormatter.chatTime(msg.readAt!)}'
            : 'Read',
      };
}
