import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/local_db_service.dart';
import '../../core/services/push_service.dart';
import '../../core/services/supabase_service.dart';
import '../chats/models/chat_preview.dart';
import 'models/message.dart';

class ConversationRepository {
  ConversationRepository(this._db);

  final LocalDbService _db;

  Future<List<ChatMessage>> loadCachedMessages(String chatId) =>
      _db.getMessages(chatId);

  ChatMessage _fromRemote(Map<String, dynamic> m) {
    final readAtRaw = m['read_at'] as String?;
    return ChatMessage(
      id: m['id'] as String,
      chatId: m['chat_id'] as String,
      senderId: m['sender_id'] as String,
      text: m['text'] as String? ?? '',
      createdAt:
          (DateTime.tryParse(m['created_at'] as String? ?? '') ?? DateTime.now())
              .toLocal(),
      status: MessageStatus.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => MessageStatus.sent,
      ),
      readAt: readAtRaw == null ? null : DateTime.tryParse(readAtRaw)?.toLocal(),
    );
  }

  Future<List<ChatMessage>> syncRemoteMessages(String chatId) async {
    if (!SupabaseService.isReady) return _db.getMessages(chatId);

    final rows = await SupabaseService.client
        .from('messages')
        .select()
        .eq('chat_id', chatId)
        .order('created_at', ascending: true);

    for (final row in rows as List<dynamic>) {
      final msg = _fromRemote(row as Map<String, dynamic>);
      await _db.upsertMessage(msg);
    }
    return _db.getMessages(chatId);
  }

  StreamSubscription<List<Map<String, dynamic>>>? subscribeToMessages({
    required String chatId,
    required void Function(ChatMessage msg) onMessage,
  }) {
    if (!SupabaseService.isReady) return null;

    return SupabaseService.client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('chat_id', chatId)
        .order('created_at')
        .listen((rows) async {
          for (final m in rows) {
            final msg = _fromRemote(m);
            await _db.upsertMessage(msg);
            onMessage(msg);
          }
        });
  }

  Future<ChatMessage> sendText({
    required ChatPreview chat,
    required String senderId,
    required String text,
  }) async {
    final now = DateTime.now();
    final id = '${now.microsecondsSinceEpoch}_$senderId';
    final msg = ChatMessage(
      id: id,
      chatId: chat.chatId,
      senderId: senderId,
      text: text.trim(),
      createdAt: now,
      status: SupabaseService.isReady
          ? MessageStatus.sent
          : MessageStatus.delivered,
    );

    await _db.upsertMessage(msg);
    await _db.upsertChat(
      ChatPreview(
        chatId: chat.chatId,
        peerId: chat.peerId,
        peerName: chat.peerName,
        peerUsername: chat.peerUsername,
        lastMessage: msg.text,
        updatedAt: now,
        paletteIndex: chat.paletteIndex,
        peerAvatarUrl: chat.peerAvatarUrl,
      ),
    );

    if (SupabaseService.isReady) {
      await SupabaseService.client.from('messages').insert({
        'id': msg.id,
        'chat_id': msg.chatId,
        'sender_id': msg.senderId,
        'text': msg.text,
        'status': 'sent',
        'created_at': now.toUtc().toIso8601String(),
      });
      await SupabaseService.client.from('chats').update({
        'last_message': msg.text,
        'updated_at': now.toUtc().toIso8601String(),
      }).eq('id', chat.chatId);
      unawaited(
        PushService.instance.sendPush(
          recipientId: chat.peerId,
          type: 'message',
          data: {
            'chat_id': chat.chatId,
            'message_id': msg.id,
            'body': msg.text,
          },
        ),
      );
    }

    return msg;
  }

  /// Marks a newly received message as delivered when recipient's app is online.
  Future<void> markDelivered(String messageId) async {
    if (!SupabaseService.isReady) return;
    try {
      await SupabaseService.client
          .from('messages')
          .update({'status': 'delivered'})
          .eq('id', messageId)
          .eq('status', 'sent');
    } on PostgrestException {
      // Non-fatal if offline
    }
  }

  /// Marks incoming messages as read with timestamp when conversation is open.
  Future<void> markIncomingRead({
    required String chatId,
    required String myUserId,
  }) async {
    if (!SupabaseService.isReady) return;
    try {
      await SupabaseService.client
          .from('messages')
          .update({
            'status': 'read',
            'read_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('chat_id', chatId)
          .neq('sender_id', myUserId)
          .neq('status', 'read');
    } on PostgrestException {
      // Non-fatal if offline
    }
  }
}
