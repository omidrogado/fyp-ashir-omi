import 'package:flutter/material.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_button.dart';
import '../../../core/widgets/glass_container.dart';
import '../../auth/auth_controller.dart';
import '../chats_repository.dart';
import '../models/chat_preview.dart';
import '../widgets/chat_tile.dart';
import '../widgets/story_avatar.dart';

/// Chats tab matching `Chats` in `lafzio-ui.html`, plus New Chat user search.
class ChatsScreen extends StatefulWidget {
  const ChatsScreen({
    super.key,
    required this.auth,
    required this.repo,
    required this.onOpenChat,
  });

  final AuthController auth;
  final ChatsRepository repo;
  final ValueChanged<ChatPreview> onOpenChat;

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final _searchCtrl = TextEditingController();
  List<ChatPreview> _chats = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cached = await widget.repo.loadCachedChats();
    if (mounted) {
      setState(() {
        _chats = cached;
        _loading = false;
      });
    }
    final uid = widget.auth.currentUser?.id;
    if (uid != null) {
      try {
        final synced = await widget.repo.syncRemoteChats(uid);
        if (mounted) setState(() => _chats = synced);
      } catch (_) {
        // Keep cached chats offline
      }
    }
  }

  Future<void> _openNewChatSheet() async {
    final uid = widget.auth.currentUser?.id;
    if (uid == null) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _NewChatSheet(
        myUserId: uid,
        repo: widget.repo,
        onSelected: (chat) {
          Navigator.of(ctx).pop();
          _load();
          widget.onOpenChat(chat);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _chats
        : _chats
            .where((ch) =>
                ch.peerName.toLowerCase().contains(query) ||
                ch.peerUsername.toLowerCase().contains(query) ||
                ch.lastMessage.toLowerCase().contains(query))
            .toList();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GlassContainer(
                          height: 44,
                          borderRadius: 22,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          borderColor: c.hairline,
                          borderWidth: 0.6,
                          child: Center(
                            child: Text(
                              SupabaseService.isReady ? 'Live' : 'Offline',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: c.accent,
                              ),
                            ),
                          ),
                        ),
                        GlassButton(
                          icon: Icons.edit_outlined,
                          semanticLabel: 'New chat',
                          onTap: _openNewChatSheet,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('Chats', style: AppTextStyles.largeTitle(c.text)),
                    const SizedBox(height: 12),
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.searchBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.search_rounded, size: 19, color: c.sec),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (_) => setState(() {}),
                              style: TextStyle(fontSize: 16, color: c.text),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                isDense: true,
                                hintText: 'Search',
                                hintStyle: TextStyle(color: c.sec, fontSize: 16),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_chats.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 94,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _chats.length.clamp(0, 6),
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final chat = _chats[i];
                            return StoryAvatar(
                              name: chat.peerName,
                              paletteIndex: chat.paletteIndex,
                              onTap: () => widget.onOpenChat(chat),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_loading)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 40, 32, 110),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 46,
                        color: c.secFaint,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No conversations yet',
                        style: AppTextStyles.bodyBold(c.text),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tap the compose icon at the top right to search a friend by username or phone.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.secondary(c.sec),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(top: 8, bottom: 110),
                sliver: SliverList.builder(
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final chat = filtered[i];
                    return ChatTile(
                      chat: chat,
                      onTap: () async {
                        await widget.repo.markRead(chat.chatId);
                        widget.onOpenChat(chat);
                        _load();
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NewChatSheet extends StatefulWidget {
  const _NewChatSheet({
    required this.myUserId,
    required this.repo,
    required this.onSelected,
  });

  final String myUserId;
  final ChatsRepository repo;
  final ValueChanged<ChatPreview> onSelected;

  @override
  State<_NewChatSheet> createState() => _NewChatSheetState();
}

class _NewChatSheetState extends State<_NewChatSheet> {
  final _ctrl = TextEditingController();
  List<PeerSearchResult> _results = [];
  bool _searching = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) {
      setState(() => _results = []);
      return;
    }
    setState(() => _searching = true);
    try {
      final hits = await widget.repo.searchUsers(
        query: q,
        myUserId: widget.myUserId,
      );
      if (mounted) setState(() => _results = hits);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('New chat', style: AppTextStyles.sectionTitle(c.text)),
          const SizedBox(height: 12),
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: c.searchBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded, size: 19, color: c.sec),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    autofocus: true,
                    onChanged: _search,
                    style: TextStyle(fontSize: 16, color: c.text),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Search username or phone (+92...)',
                      hintStyle: TextStyle(color: c.sec),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (!SupabaseService.isReady)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: c.accentSoft,
                child: Icon(Icons.cloud_off_rounded, color: c.accent),
              ),
              title: Text(
                'Supabase not connected yet',
                style: AppTextStyles.bodyBold(c.text),
              ),
              subtitle: Text(
                'Add SUPABASE_URL & SUPABASE_ANON_KEY to search real users, or start a local offline preview chat.',
                style: AppTextStyles.secondary(c.sec),
              ),
              trailing: TextButton(
                onPressed: () async {
                  final preview = await widget.repo.getOrCreateChat(
                    myUserId: widget.myUserId,
                    peer: const PeerSearchResult(
                      id: 'local_demo_peer',
                      name: 'Sara Khan (Local Test)',
                      username: 'sara_local',
                      phone: '+92 300 0000000',
                    ),
                  );
                  widget.onSelected(preview);
                },
                child: const Text('Local test'),
              ),
            )
          else if (_searching)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_results.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                _ctrl.text.trim().isEmpty
                    ? 'Enter a friend’s username or phone number.'
                    : 'No users found.',
                style: AppTextStyles.secondary(c.sec),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (_, i) {
                  final peer = _results[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AppAvatar(
                      name: peer.name,
                      size: 44,
                      paletteIndex: peer.id.hashCode.abs(),
                    ),
                    title: Text(peer.name, style: AppTextStyles.bodyBold(c.text)),
                    subtitle: Text(
                      '@${peer.username} · ${peer.phone}',
                      style: AppTextStyles.secondary(c.sec),
                    ),
                    onTap: () async {
                      final chat = await widget.repo.getOrCreateChat(
                        myUserId: widget.myUserId,
                        peer: peer,
                      );
                      widget.onSelected(chat);
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
