enum MessageStatus { sending, sent, delivered, read }

enum MessageMediaType { text, image, video, document }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.text,
    required this.createdAt,
    this.status = MessageStatus.sent,
    this.readAt,
    this.mediaType = MessageMediaType.text,
    this.mediaUrl,
    this.mediaName,
  });

  final String id;
  final String chatId;
  final String senderId;
  final String text;
  final DateTime createdAt;
  final MessageStatus status;
  final DateTime? readAt;
  final MessageMediaType mediaType;
  final String? mediaUrl;
  final String? mediaName;

  String get displayMediaName {
    final raw = mediaName ?? '';
    final idx = raw.lastIndexOf('|dur:');
    return idx >= 0 ? raw.substring(0, idx) : raw;
  }

  int get mediaDurationSecs {
    final raw = mediaName ?? '';
    final idx = raw.lastIndexOf('|dur:');
    if (idx < 0) return 0;
    return int.tryParse(raw.substring(idx + 5)) ?? 0;
  }

  String? get videoThumbnailUrl {
    if (mediaType != MessageMediaType.video) return null;
    final url = mediaUrl;
    if (url == null || !url.startsWith('http')) return null;
    return '$url.thumb.jpg';
  }

  String get previewLabel {
    final trimmed = text.trim();
    return switch (mediaType) {
      MessageMediaType.text => trimmed,
      MessageMediaType.image => trimmed.isEmpty ? 'Photo' : 'Photo: $trimmed',
      MessageMediaType.video => trimmed.isEmpty ? 'Video' : 'Video: $trimmed',
      MessageMediaType.document =>
        trimmed.isNotEmpty ? trimmed : (displayMediaName.isNotEmpty ? displayMediaName : 'Document'),
    };
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'chat_id': chatId,
        'sender_id': senderId,
        'text': text,
        'created_at': createdAt.millisecondsSinceEpoch,
        'status': status.name,
        'read_at': readAt?.millisecondsSinceEpoch,
        'media_type': mediaType.name,
        'media_url': mediaUrl,
        'media_name': mediaName,
      };

  factory ChatMessage.fromMap(Map<String, dynamic> m) => ChatMessage(
        id: m['id'] as String,
        chatId: m['chat_id'] as String,
        senderId: m['sender_id'] as String,
        text: m['text'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (m['created_at'] as num).toInt(),
        ),
        status: MessageStatus.values.firstWhere(
          (s) => s.name == m['status'],
          orElse: () => MessageStatus.sent,
        ),
        readAt: m['read_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                (m['read_at'] as num).toInt(),
              ),
        mediaType: MessageMediaType.values.firstWhere(
          (t) => t.name == m['media_type'],
          orElse: () => MessageMediaType.text,
        ),
        mediaUrl: m['media_url'] as String?,
        mediaName: m['media_name'] as String?,
      );
}
