import '../../core/services/local_db_service.dart';
import '../../core/services/supabase_service.dart';
import 'models/chat_preview.dart';

class PeerSearchResult {
  const PeerSearchResult({
    required this.id,
    required this.name,
    required this.username,
    required this.phone,
    this.avatarUrl,
    this.role,
  });

  final String id;
  final String name;
  final String username;
  final String phone;
  final String? avatarUrl;
  final String? role;
}

class ChatsRepository {
  ChatsRepository(this._db);

  final LocalDbService _db;

  Future<List<ChatPreview>> loadCachedChats() => _db.getChats();

  Future<List<ChatPreview>> syncRemoteChats(String myUserId) async {
    if (!SupabaseService.isReady) return _db.getChats();

    final rows = await SupabaseService.client
        .from('chats')
        .select('id, user1_id, user2_id, last_message, updated_at')
        .or('user1_id.eq.$myUserId,user2_id.eq.$myUserId')
        .order('updated_at', ascending: false);

    for (final row in rows as List<dynamic>) {
      final map = row as Map<String, dynamic>;
      final u1 = map['user1_id'] as String;
      final u2 = map['user2_id'] as String;
      final peerId = u1 == myUserId ? u2 : u1;

      Map<String, dynamic>? peer;
      try {
        peer = await SupabaseService.client
            .from('profiles')
            .select('name, username, avatar_url, role')
            .eq('id', peerId)
            .maybeSingle();
      } catch (_) {
        peer = await SupabaseService.client
            .from('profiles')
            .select('name, username')
            .eq('id', peerId)
            .maybeSingle();
      }

      final chat = ChatPreview(
        chatId: map['id'] as String,
        peerId: peerId,
        peerName: (peer?['name'] as String?) ?? 'User',
        peerUsername: (peer?['username'] as String?) ?? '',
        lastMessage: (map['last_message'] as String?) ?? '',
        updatedAt:
            (DateTime.tryParse(map['updated_at'] as String? ?? '') ??
                    DateTime.now())
                .toLocal(),
        paletteIndex: peerId.hashCode.abs(),
        peerAvatarUrl: peer?['avatar_url'] as String?,
        peerRole: peer?['role'] as String?,
      );
      await _db.upsertChat(chat);
    }

    return _db.getChats();
  }

  /// Searches registered users by username or phone number (SRDS LFR-004).
  Future<List<PeerSearchResult>> searchUsers({
    required String query,
    required String myUserId,
  }) async {
    final q = query.trim();
    if (q.isEmpty || !SupabaseService.isReady) return [];

    List<dynamic> rows;
    try {
      rows = await SupabaseService.client
          .from('profiles')
          .select('id, name, username, phone, avatar_url, role')
          .neq('id', myUserId)
          .or('username.ilike.%$q%,phone.ilike.%$q%,name.ilike.%$q%')
          .limit(20);
    } catch (_) {
      rows = await SupabaseService.client
          .from('profiles')
          .select('id, name, username, phone')
          .neq('id', myUserId)
          .or('username.ilike.%$q%,phone.ilike.%$q%,name.ilike.%$q%')
          .limit(20);
    }

    return rows.map((r) {
      final m = r as Map<String, dynamic>;
      return PeerSearchResult(
        id: m['id'] as String,
        name: m['name'] as String? ?? 'User',
        username: m['username'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
        avatarUrl: m['avatar_url'] as String?,
        role: m['role'] as String?,
      );
    }).toList();
  }

  /// Creates or returns an existing 1-to-1 chat between [myUserId] and [peer].
  Future<ChatPreview> getOrCreateChat({
    required String myUserId,
    required PeerSearchResult peer,
  }) async {
    final ids = [myUserId, peer.id]..sort();
    final chatId = '${ids[0]}_${ids[1]}';

    if (SupabaseService.isReady) {
      await SupabaseService.client.from('chats').upsert({
        'id': chatId,
        'user1_id': ids[0],
        'user2_id': ids[1],
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }

    final preview = ChatPreview(
      chatId: chatId,
      peerId: peer.id,
      peerName: peer.name,
      peerUsername: peer.username,
      lastMessage: '',
      updatedAt: DateTime.now(),
      paletteIndex: peer.id.hashCode.abs(),
      peerAvatarUrl: peer.avatarUrl,
      peerRole: peer.role,
    );
    await _db.upsertChat(preview);
    return preview;
  }

  Future<void> markRead(String chatId) => _db.clearUnread(chatId);
}
