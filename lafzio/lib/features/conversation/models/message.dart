enum MessageStatus { sending, sent, delivered, read }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.text,
    required this.createdAt,
    this.status = MessageStatus.sent,
  });

  final String id;
  final String chatId;
  final String senderId;
  final String text;
  final DateTime createdAt;
  final MessageStatus status;

  Map<String, dynamic> toMap() => {
        'id': id,
        'chat_id': chatId,
        'sender_id': senderId,
        'text': text,
        'created_at': createdAt.millisecondsSinceEpoch,
        'status': status.name,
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
      );
}
