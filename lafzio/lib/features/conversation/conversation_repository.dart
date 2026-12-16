import 'dart:async';
import 'dart:typed_data';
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

  /// Fetches the peer's communication mode ('deaf' or 'hearing') from Supabase
  /// and caches it locally so the conversation header stays accurate offline too.
  Future<String?> fetchPeerRole(String peerId) async {
    if (!SupabaseService.isReady || peerId.isEmpty) return null;
    try {
      final row = await SupabaseService.client
          .from('profiles')
          .select('role')
          .eq('id', peerId)
          .maybeSingle();
      final role = row?['role'] as String?;
      if (role == 'deaf' || role == 'hearing') {
        await _db.updatePeerRole(peerId, role!);
        return role;
      }
    } catch (_) {
      // Offline or unavailable; caller falls back to cached role.
    }
    return null;
  }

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
      mediaType: MessageMediaType.values.firstWhere(
        (t) => t.name == m['media_type'],
        orElse: () => MessageMediaType.text,
      ),
      mediaUrl: m['media_url'] as String?,
      mediaName: m['media_name'] as String?,
    );
  }

  Future<List<ChatMessage>> syncRemoteMessages(String chatId) async {
    if (!SupabaseService.isReady) return _db.getMessages(chatId);

    final rows = await SupabaseService.client
        .from('messages')
        .select()
        .eq('chat_id', chatId)
        .order('created_at', ascending: true);

    final parsed = [
      for (final row in rows as List<dynamic>)
        _fromRemote(row as Map<String, dynamic>),
    ];
    await _db.upsertMessages(parsed);
    return _db.getMessages(chatId);
  }

  StreamSubscription<List<Map<String, dynamic>>>? subscribeToMessages({
    required String chatId,
    required void Function(List<ChatMessage> updated) onMessages,
  }) {
    if (!SupabaseService.isReady) return null;
    final lastSignatures = <String, String>{};

    return SupabaseService.client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('chat_id', chatId)
        .order('created_at')
        .listen((rows) async {
          final changed = <ChatMessage>[];
          for (final m in rows) {
            final id = m['id']?.toString() ?? '';
            final sig =
                '${m['status']}_${m['read_at']}_${m['media_url']}_${m['text']}';
            if (lastSignatures[id] == sig) continue;
            lastSignatures[id] = sig;
            changed.add(_fromRemote(m));
          }
          if (changed.isEmpty) return;
          await _db.upsertMessages(changed);
          onMessages(changed);
        });
  }

  Future<ChatMessage> sendText({
    required ChatPreview chat,
    required String senderId,
    required String text,
    void Function(ChatMessage optimistic)? onOptimistic,
  }) async {
    final now = DateTime.now();
    final id = '${now.microsecondsSinceEpoch}_$senderId';
    final cleanText = text.trim();
    if (onOptimistic != null) {
      onOptimistic(
        ChatMessage(
          id: id,
          chatId: chat.chatId,
          senderId: senderId,
          text: cleanText,
          createdAt: now,
          status: SupabaseService.isReady
              ? MessageStatus.sending
              : MessageStatus.delivered,
        ),
      );
    }
    final msg = ChatMessage(
      id: id,
      chatId: chat.chatId,
      senderId: senderId,
      text: cleanText,
      createdAt: now,
      status: SupabaseService.isReady
          ? MessageStatus.sent
          : MessageStatus.delivered,
    );
    return _persistAndPublishMessage(chat: chat, msg: msg);
  }

  /// Uploads an image, video, or document to Supabase Storage (`chat-media`)
  /// and publishes a media message in the conversation.
  Future<ChatMessage> sendMedia({
    required ChatPreview chat,
    required String senderId,
    required MessageMediaType mediaType,
    required Uint8List bytes,
    required String fileName,
    String caption = '',
    String? contentType,
    String? localFilePath,
    Uint8List? thumbnailBytes,
    int durationSecs = 0,
    String? messageId,
    DateTime? createdAt,
    void Function(ChatMessage optimistic)? onOptimistic,
  }) async {
    final now = createdAt ?? DateTime.now();
    final id = messageId ?? '${now.microsecondsSinceEpoch}_$senderId';
    final cleanCaption = caption.trim();
    final storedName =
        durationSecs > 0 ? '$fileName|dur:$durationSecs' : fileName;

    if (onOptimistic != null) {
      onOptimistic(
        ChatMessage(
          id: id,
          chatId: chat.chatId,
          senderId: senderId,
          text: cleanCaption,
          createdAt: now,
          status: SupabaseService.isReady
              ? MessageStatus.sending
              : MessageStatus.delivered,
          mediaType: mediaType,
          mediaUrl: localFilePath,
          mediaName: storedName,
        ),
      );
    }

    String? remoteUrl = localFilePath;

    if (SupabaseService.isReady) {
      final safeName =
          fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final storagePath = '${chat.chatId}/${id}_$safeName';
      final bucket = SupabaseService.client.storage.from('chat-media');
      await Future.wait([
        bucket.uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType ?? _guessMimeType(fileName, mediaType),
            upsert: true,
          ),
        ),
        if (thumbnailBytes != null && thumbnailBytes.isNotEmpty)
          bucket.uploadBinary(
            '$storagePath.thumb.jpg',
            thumbnailBytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          ),
      ]);
      remoteUrl = bucket.getPublicUrl(storagePath);
    }

    final msg = ChatMessage(
      id: id,
      chatId: chat.chatId,
      senderId: senderId,
      text: cleanCaption,
      createdAt: now,
      status: SupabaseService.isReady
          ? MessageStatus.sent
          : MessageStatus.delivered,
      mediaType: mediaType,
      mediaUrl: remoteUrl,
      mediaName: storedName,
    );
    return _persistAndPublishMessage(chat: chat, msg: msg);
  }

  String _guessMimeType(String fileName, MessageMediaType mediaType) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.mp4')) return 'video/mp4';
    if (lower.endsWith('.mov')) return 'video/quicktime';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    return switch (mediaType) {
      MessageMediaType.image => 'image/jpeg',
      MessageMediaType.video => 'video/mp4',
      MessageMediaType.document => 'application/octet-stream',
      MessageMediaType.text => 'text/plain',
    };
  }

  Future<ChatMessage> _persistAndPublishMessage({
    required ChatPreview chat,
    required ChatMessage msg,
  }) async {
    final preview = msg.previewLabel;
    await _db.upsertMessage(msg);
    await _db.upsertChat(
      ChatPreview(
        chatId: chat.chatId,
        peerId: chat.peerId,
        peerName: chat.peerName,
        peerUsername: chat.peerUsername,
        lastMessage: preview,
        updatedAt: msg.createdAt,
        paletteIndex: chat.paletteIndex,
        peerAvatarUrl: chat.peerAvatarUrl,
        peerRole: chat.peerRole,
      ),
    );

    if (SupabaseService.isReady) {
      final row = <String, dynamic>{
        'id': msg.id,
        'chat_id': msg.chatId,
        'sender_id': msg.senderId,
        'text': msg.text.isEmpty && msg.mediaType != MessageMediaType.text
            ? ''
            : msg.text,
        'status': 'sent',
        'created_at': msg.createdAt.toUtc().toIso8601String(),
        if (msg.mediaType != MessageMediaType.text) ...{
          'media_type': msg.mediaType.name,
          'media_url': msg.mediaUrl,
          'media_name': msg.mediaName,
        },
      };
      await SupabaseService.client.from('messages').insert(row);
      await SupabaseService.client.from('chats').update({
        'last_message': preview,
        'updated_at': msg.createdAt.toUtc().toIso8601String(),
      }).eq('id', chat.chatId);
      unawaited(
        PushService.instance.sendPush(
          recipientId: chat.peerId,
          type: 'message',
          data: {
            'chat_id': chat.chatId,
            'message_id': msg.id,
            'body': preview,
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
