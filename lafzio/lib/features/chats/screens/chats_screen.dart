import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/glass_button.dart';
import '../../auth/auth_controller.dart';
import '../chats_repository.dart';
import '../models/chat_preview.dart';
import '../widgets/chat_tile.dart';
import '../widgets/story_avatar.dart';

/// Chats tab matching `Lafzio: Chats` redesign:
/// ambient gradient header with Lafzio wordmark, collapsible live circles into
/// a top mini stack on scroll, pill search bar, and scrollable chat list.
class ChatsScreen extends StatefulWidget {
  const ChatsScreen({
    super.key,
    required this.auth,
    required this.repo,
    required this.onOpenChat,
    this.onlineUserIds,
    this.onUnreadCountChanged,
  });

  final AuthController auth;
  final ChatsRepository repo;
  final ValueChanged<ChatPreview> onOpenChat;
  final ValueListenable<Set<String>>? onlineUserIds;
  final ValueChanged<int>? onUnreadCountChanged;

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  final _listCtrl = ScrollController();
  List<ChatPreview> _chats = [];
  bool _loading = true;
  bool _collapsed = false;
  DateTime _collapsedAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onSearchFocusChanged);
    _listCtrl.addListener(_onListScroll);
    widget.onlineUserIds?.addListener(_onOnlineChanged);
    _load();
  }

  @override
  void didUpdateWidget(covariant ChatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onlineUserIds != widget.onlineUserIds) {
      oldWidget.onlineUserIds?.removeListener(_onOnlineChanged);
      widget.onlineUserIds?.addListener(_onOnlineChanged);
    }
  }

  void _onOnlineChanged() {
    if (!mounted) return;
    final onlineIds = widget.onlineUserIds?.value ?? const <String>{};
    final hasOnline = _chats.any((ch) => onlineIds.contains(ch.peerId));
    setState(() {
      if (!hasOnline) _collapsed = false;
    });
  }

  void _onSearchFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onListScroll() {
    if (!_listCtrl.hasClients) return;
    final t = _listCtrl.offset;
    if (!_collapsed && t > 32) {
      _collapsedAt = DateTime.now();
      setState(() => _collapsed = true);
    } else if (_collapsed &&
        t <= 4 &&
        DateTime.now().difference(_collapsedAt) >
            const Duration(milliseconds: 550)) {
      setState(() => _collapsed = false);
    }
  }

  void _expandStories() {
    if (_listCtrl.hasClients && _listCtrl.offset > 0) {
      _listCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
    if (_collapsed) {
      setState(() => _collapsed = false);
    }
  }

  @override
  void dispose() {
    _searchFocus.removeListener(_onSearchFocusChanged);
    _listCtrl.removeListener(_onListScroll);
    widget.onlineUserIds?.removeListener(_onOnlineChanged);
    _searchFocus.dispose();
    _searchCtrl.dispose();
    _listCtrl.dispose();
    super.dispose();
  }

  void _emitUnreadCount(List<ChatPreview> chats) {
    final unread = chats.where((ch) => ch.unreadCount > 0).length;
    widget.onUnreadCountChanged?.call(unread);
  }

  Future<void> _load() async {
    final cached = await widget.repo.loadCachedChats();
    if (mounted) {
      setState(() {
        _chats = cached;
        _loading = false;
      });
      _emitUnreadCount(cached);
    }
    final uid = widget.auth.currentUser?.id;
    if (uid != null) {
      try {
        final synced = await widget.repo.syncRemoteChats(uid);
        if (mounted) {
          setState(() => _chats = synced);
          _emitUnreadCount(synced);
        }
      } catch (_) {
        // Keep cached chats offline
      }
    }
  }

  Future<void> _openChat(ChatPreview chat) async {
    await widget.repo.markRead(chat.chatId);
    widget.onOpenChat(chat);
    _load();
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
    final onlineIds = widget.onlineUserIds?.value ?? const <String>{};
    final onlineChats =
        _chats.where((ch) => onlineIds.contains(ch.peerId)).toList();
    final topGlow = Color.alphaBlend(c.accentSoft, c.bg);

    return Container(
      decoration: BoxDecoration(
        color: c.bg,
        gradient: RadialGradient(
          center: const Alignment(0, -1.06),
          radius: 1.05,
          stops: const [0.0, 0.72],
          colors: [topGlow, c.bg],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header: Lafzio wordmark + collapsed mini stack + New chat button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 0),
              child: SizedBox(
                height: 44,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ShaderMask(
                          blendMode: BlendMode.srcIn,
                          shaderCallback: (bounds) => LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            stops: const [0.3, 1.0],
                            colors: [c.accent, const Color(0xFF5BE0FF)],
                          ).createShader(bounds),
                          child: const Text(
                            'Lafzio',
                            style: TextStyle(
                              fontFamilyFallback: [
                                'Fredoka',
                                'Nunito',
                                'sans-serif-rounded',
                              ],
                              fontSize: 31,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                              height: 1.1,
                              color: Colors.white,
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
                    if (onlineChats.isNotEmpty)
                      IgnorePointer(
                        ignoring: !_collapsed,
                        child: GestureDetector(
                          onTap: _expandStories,
                          child: AnimatedSlide(
                            duration: const Duration(milliseconds: 350),
                            curve: Curves.easeOutCubic,
                            offset:
                                _collapsed ? Offset.zero : const Offset(0, 0.25),
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 260),
                              opacity: _collapsed ? 1.0 : 0.0,
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 420),
                                curve: Curves.easeOutBack,
                                scale: _collapsed ? 1.0 : 0.5,
                                child: _MiniStoryStack(
                                  chats: onlineChats.take(3).toList(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Live circles row (only shown when peers are actually online)
            if (onlineChats.isNotEmpty)
              ClipRect(
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  heightFactor: _collapsed ? 0.0 : 1.0,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 260),
                    opacity: _collapsed ? 0.0 : 1.0,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      scale: _collapsed ? 0.88 : 1.0,
                      child: SizedBox(
                        height: 112,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                          scrollDirection: Axis.horizontal,
                          itemCount: onlineChats.length.clamp(0, 8),
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 14),
                          itemBuilder: (_, i) {
                            final chat = onlineChats[i];
                            return StoryAvatar(
                              name: chat.peerName,
                              paletteIndex: chat.paletteIndex,
                              avatarUrl: chat.peerAvatarUrl,
                              onTap: () => _openChat(chat),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Pill search bar
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 44,
              margin: const EdgeInsets.fromLTRB(18, 16, 18, 0),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: c.searchBg,
                borderRadius: BorderRadius.circular(22),
                border: _searchFocus.hasFocus
                    ? Border.all(color: c.accent, width: 2)
                    : null,
                boxShadow: _searchFocus.hasFocus
                    ? [
                        BoxShadow(
                          color: c.accentSoft,
                          spreadRadius: 4,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 19, color: c.sec),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      focusNode: _searchFocus,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(fontSize: 17, color: c.text),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        hintText: 'Search',
                        hintStyle: TextStyle(color: c.sec, fontSize: 17),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Scrollable chat list
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : filtered.isEmpty
                        ? LayoutBuilder(
                            builder: (context, constraints) =>
                                SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    32,
                                    40,
                                    32,
                                    118,
                                  ),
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
                                        query.isEmpty
                                            ? 'No conversations yet'
                                            : 'No matching chats',
                                        style: AppTextStyles.bodyBold(c.text),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        query.isEmpty
                                            ? 'Tap the compose icon at the top right to search a friend by username or phone.'
                                            : 'Try searching another name or username.',
                                        textAlign: TextAlign.center,
                                        style: AppTextStyles.secondary(c.sec),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: _listCtrl,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.only(top: 12, bottom: 118),
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final chat = filtered[i];
                              return ChatTile(
                                chat: chat,
                                onTap: () => _openChat(chat),
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStoryStack extends StatelessWidget {
  const _MiniStoryStack({required this.chats});

  final List<ChatPreview> chats;

  @override
  Widget build(BuildContext context) {
    if (chats.isEmpty) return const SizedBox.shrink();
    const size = 36.0;
    const step = 25.0; // 36 - 11px overlap
    return Semantics(
      button: true,
      label: 'Show live users',
      excludeSemantics: true,
      child: SizedBox(
        width: size + (chats.length - 1) * step,
        height: size,
        child: Stack(
          children: [
            for (var i = 0; i < chats.length; i++)
              Positioned(
                left: i * step,
                child: StoryRingAvatar(
                  name: chats[i].peerName,
                  size: size,
                  ringWidth: 2,
                  gapWidth: 1.5,
                  showGlow: false,
                  paletteIndex: chats[i].paletteIndex,
                  avatarUrl: chats[i].peerAvatarUrl,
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
                      avatarUrl: peer.avatarUrl,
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
