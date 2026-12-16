class ChatPreview {
  const ChatPreview({
    required this.chatId,
    required this.peerId,
    required this.peerName,
    required this.peerUsername,
    required this.lastMessage,
    required this.updatedAt,
    this.unreadCount = 0,
    this.isOnline = false,
    this.paletteIndex = 0,
    this.peerAvatarUrl,
    this.peerRole,
  });

  final String chatId;
  final String peerId;
  final String peerName;
  final String peerUsername;
  final String lastMessage;
  final DateTime updatedAt;
  final int unreadCount;
  final bool isOnline;
  final int paletteIndex;
  final String? peerAvatarUrl;
  final String? peerRole;

  Map<String, dynamic> toMap() => {
        'chat_id': chatId,
        'peer_id': peerId,
        'peer_name': peerName,
        'peer_username': peerUsername,
        'last_message': lastMessage,
        'updated_at': updatedAt.millisecondsSinceEpoch,
        'unread_count': unreadCount,
        'palette_index': paletteIndex,
        'peer_avatar_url': peerAvatarUrl,
        'peer_role': peerRole,
      };

  factory ChatPreview.fromMap(Map<String, dynamic> m) => ChatPreview(
        chatId: m['chat_id'] as String,
        peerId: m['peer_id'] as String,
        peerName: m['peer_name'] as String,
        peerUsername: m['peer_username'] as String? ?? '',
        lastMessage: m['last_message'] as String? ?? '',
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['updated_at'] as num?)?.toInt() ?? 0,
        ),
        unreadCount: (m['unread_count'] as num?)?.toInt() ?? 0,
        paletteIndex: (m['palette_index'] as num?)?.toInt() ?? 0,
        peerAvatarUrl: m['peer_avatar_url'] as String?,
        peerRole: m['peer_role'] as String?,
      );
}
