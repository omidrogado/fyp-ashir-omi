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
import '../widgets/attachment_sheet.dart';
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
  bool _uploadingMedia = false;
  late String? _peerRole = widget.chat.peerRole;

  String get _myId => widget.auth.currentUser?.id ?? 'me';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _refreshPeerRole() async {
    final role = await widget.repo.fetchPeerRole(widget.chat.peerId);
    if (mounted && role != null && role != _peerRole) {
      setState(() => _peerRole = role);
    }
  }

  Future<void> _init() async {
    unawaited(_refreshPeerRole());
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
      onMessages: (batch) {
        if (!mounted) return;
        bool addedNew = false;
        bool needsMarkRead = false;
        setState(() {
          for (final msg in batch) {
            final idx = _messages.indexWhere((m) => m.id == msg.id);
            if (idx >= 0) {
              _messages[idx] = msg;
            } else {
              _messages.add(msg);
              addedNew = true;
            }
            if (msg.senderId != _myId && msg.status != MessageStatus.read) {
              needsMarkRead = true;
            }
          }
        });
        if (needsMarkRead) {
          widget.repo.markIncomingRead(
            chatId: widget.chat.chatId,
            myUserId: _myId,
          );
        }
        if (addedNew) _scrollToBottom();
      },
    );
  }

  void _upsertLocalMessage(ChatMessage msg) {
    final idx = _messages.indexWhere((m) => m.id == msg.id);
    if (idx >= 0) {
      _messages[idx] = msg;
    } else {
      _messages.add(msg);
    }
  }

  Future<void> _send([String? quickText]) async {
    final text = (quickText ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    if (quickText == null) _inputCtrl.clear();

    final msg = await widget.repo.sendText(
      chat: widget.chat,
      senderId: _myId,
      text: text,
      onOptimistic: (optimistic) {
        if (!mounted) return;
        setState(() => _upsertLocalMessage(optimistic));
        _scrollToBottom();
      },
    );
    if (!mounted) return;
    setState(() => _upsertLocalMessage(msg));
  }

  Future<void> _sendAttachments(List<PickedAttachment> attachments) async {
    if (attachments.isEmpty) return;
    setState(() => _uploadingMedia = true);
    final baseTime = DateTime.now();
    try {
      await Future.wait([
        for (int i = 0; i < attachments.length; i++)
          () async {
            final attachment = attachments[i];
            final itemTime = baseTime.add(Duration(milliseconds: i * 10));
            final itemId = '${itemTime.microsecondsSinceEpoch}_$_myId';
            final msg = await widget.repo.sendMedia(
              chat: widget.chat,
              senderId: _myId,
              mediaType: attachment.mediaType,
              bytes: attachment.bytes,
              fileName: attachment.fileName,
              caption: attachment.caption,
              localFilePath: attachment.localFilePath,
              thumbnailBytes: attachment.thumbnailBytes,
              durationSecs: attachment.durationSecs,
              messageId: itemId,
              createdAt: itemTime,
              onOptimistic: (optimistic) {
                if (attachment.mediaType == MessageMediaType.image) {
                  MessageBubble.cachePreviewBytes(
                    optimistic.id,
                    attachment.bytes,
                  );
                } else if (attachment.mediaType == MessageMediaType.video &&
                    attachment.thumbnailBytes != null) {
                  MessageBubble.cachePreviewBytes(
                    optimistic.id,
                    attachment.thumbnailBytes!,
                  );
                }
                if (!mounted) return;
                setState(() => _upsertLocalMessage(optimistic));
                if (i == attachments.length - 1) _scrollToBottom();
              },
            );
            if (!mounted) return;
            setState(() => _upsertLocalMessage(msg));
          }(),
      ]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not send file: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingMedia = false);
    }
  }

  void _openAttachmentSheet() {
    AttachmentSheet.show(
      context,
      onPicked: _sendAttachments,
    );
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
            // Top bar: Back button + DP + bold name & Deaf/Hearing state + video call
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  GlassButton(
                    icon: Icons.chevron_left_rounded,
                    iconSize: 26,
                    semanticLabel: 'Back',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  AppAvatar(
                    name: widget.chat.peerName,
                    size: 42,
                    paletteIndex: widget.chat.paletteIndex,
                    avatarUrl: widget.chat.peerAvatarUrl,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: _buildPeerHeaderTitle(c)),
                  const SizedBox(width: 8),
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
                          key: ValueKey(msg.id),
                          messageId: msg.id,
                          text: msg.text,
                          isMine: isMine,
                          timeLabel: DateFormatter.chatTime(msg.createdAt),
                          statusLabel: isMine ? _statusText(msg) : null,
                          mediaType: msg.mediaType,
                          mediaUrl: msg.mediaUrl,
                          mediaName: msg.displayMediaName,
                          durationSecs: msg.mediaDurationSecs,
                        );
                      },
                    ),
            ),
            if (_uploadingMedia)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            QuickReplies(onSelect: (reply) => _send(reply)),
            const SizedBox(height: 6),
            MessageInput(
              controller: _inputCtrl,
              onSend: _send,
              onAttachTap: _openAttachmentSheet,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeerHeaderTitle(LafzioColors c) {
    final role = _peerRole;
    final hasRole = role == 'deaf' || role == 'hearing';
    final isDeaf = role == 'deaf';
    final stateColor = isDeaf ? c.tileEar : c.accent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final textScaler = MediaQuery.textScalerOf(context);
            final dir = Directionality.of(context);
            const candidateSizes = [17.0, 16.0, 15.0, 14.0, 13.0];
            var chosenSize = candidateSizes.last;
            var fitsSingleLine = false;

            for (final size in candidateSizes) {
              final painter = TextPainter(
                text: TextSpan(
                  text: widget.chat.peerName,
                  style: TextStyle(
                    fontSize: size,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    height: 1.15,
                  ),
                ),
                maxLines: 1,
                textDirection: dir,
                textScaler: textScaler,
              )..layout(maxWidth: constraints.maxWidth);
              final exceeded = painter.didExceedMaxLines;
              painter.dispose();
              if (!exceeded) {
                chosenSize = size;
                fitsSingleLine = true;
                break;
              }
            }

            return Text(
              widget.chat.peerName,
              maxLines: fitsSingleLine ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: chosenSize,
                fontWeight: FontWeight.w700,
                color: c.text,
                letterSpacing: -0.2,
                height: 1.15,
              ),
            );
          },
        ),
        if (hasRole) ...[
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isDeaf
                    ? Icons.hearing_disabled_rounded
                    : Icons.hearing_rounded,
                size: 13,
                color: stateColor,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  isDeaf ? 'Deaf' : 'Hearing',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: stateColor,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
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
