import 'dart:ui' show ImageFilter;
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

class _ChatsScreenState extends State<ChatsScreen>
    with SingleTickerProviderStateMixin {
  static const double _kStoriesHeight = 112.0;

  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  final _listCtrl = ScrollController();
  final ValueNotifier<double> _collapseProgress = ValueNotifier(0.0);
  late final AnimationController _enterCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1650),
  )..forward();
  List<ChatPreview> _chats = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onSearchFocusChanged);
    _listCtrl.addListener(_onListScroll);
    widget.onlineUserIds?.addListener(_onOnlineChanged);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _enterCtrl.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant ChatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onlineUserIds != widget.onlineUserIds) {
      oldWidget.onlineUserIds?.removeListener(_onOnlineChanged);
      widget.onlineUserIds?.addListener(_onOnlineChanged);
    }
  }

  bool get _hasOnlinePeers {
    final onlineIds = widget.onlineUserIds?.value ?? const <String>{};
    return _chats.any((ch) => onlineIds.contains(ch.peerId));
  }

  void _onOnlineChanged() {
    if (!mounted) return;
    setState(() {
      if (!_hasOnlinePeers) {
        _collapseProgress.value = 0.0;
      } else {
        _syncScrollProgress();
      }
    });
  }

  void _onSearchFocusChanged() {
    if (mounted) setState(() {});
  }

  void _onListScroll() {
    _syncScrollProgress();
  }

  void _syncScrollProgress() {
    if (!_listCtrl.hasClients || !_hasOnlinePeers) {
      if (_collapseProgress.value != 0.0) _collapseProgress.value = 0.0;
      return;
    }
    final next = (_listCtrl.offset / _kStoriesHeight).clamp(0.0, 1.0);
    if ((next - _collapseProgress.value).abs() > 0.002) {
      _collapseProgress.value = next;
    }
  }

  void _expandStories() {
    if (_listCtrl.hasClients && _listCtrl.offset > 0) {
      _listCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    } else {
      _collapseProgress.value = 0.0;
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
    _collapseProgress.dispose();
    _enterCtrl.dispose();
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
                        AnimatedBuilder(
                          animation: _enterCtrl,
                          builder: (context, wordmark) {
                            final t = const Interval(
                              0.03,
                              0.45,
                              curve: Curves.easeOutCubic,
                            ).transform(_enterCtrl.value);
                            final sigma = 7.0 * (1.0 - t);
                            final blurred = sigma > 0.05
                                ? ImageFiltered(
                                    imageFilter: ImageFilter.blur(
                                      sigmaX: sigma,
                                      sigmaY: sigma,
                                    ),
                                    child: wordmark,
                                  )
                                : wordmark!;
                            return Opacity(
                              opacity: t.clamp(0.0, 1.0),
                              child: Transform.translate(
                                offset: Offset(0, -10.0 * (1.0 - t)),
                                child: blurred,
                              ),
                            );
                          },
                          child: ShaderMask(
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
                        ),
                        AnimatedBuilder(
                          animation: _enterCtrl,
                          builder: (context, btn) {
                            final t = const Interval(
                              0.12,
                              0.48,
                              curve: Curves.easeOutBack,
                            ).transform(_enterCtrl.value);
                            return Opacity(
                              opacity: t.clamp(0.0, 1.0),
                              child: Transform.scale(
                                scale: 0.5 + 0.5 * t,
                                child: btn,
                              ),
                            );
                          },
                          child: GlassButton(
                            icon: Icons.edit_outlined,
                            semanticLabel: 'New chat',
                            onTap: _openNewChatSheet,
                          ),
                        ),
                      ],
                    ),
                    if (onlineChats.isNotEmpty)
                      ValueListenableBuilder<double>(
                        valueListenable: _collapseProgress,
                        builder: (context, p, _) {
                          final visible = p > 0.1;
                          return IgnorePointer(
                            ignoring: !visible,
                            child: GestureDetector(
                              onTap: _expandStories,
                              child: _MiniStoryStack(
                                chats: onlineChats.take(3).toList(),
                                progress: p,
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),

            // Pinned collapsible stories + search bar above scrollable chat list
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: CustomScrollView(
                  controller: _listCtrl,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _StoriesAndSearchDelegate(
                        colors: c,
                        onlineChats: onlineChats,
                        searchCtrl: _searchCtrl,
                        searchFocus: _searchFocus,
                        onSearchChanged: () => setState(() {}),
                        onOpenChat: _openChat,
                        storiesHeight: _kStoriesHeight,
                        enterAnimation: _enterCtrl,
                      ),
                    ),
                    if (_loading)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (filtered.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(32, 40, 32, 118),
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
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.only(top: 4, bottom: 118),
                        sliver: SliverList.builder(
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final chat = filtered[i];
                            final tile = ChatTile(
                              chat: chat,
                              onTap: () => _openChat(chat),
                            );
                            if (i >= 8 || _enterCtrl.isCompleted) {
                              return tile;
                            }
                            final start = (0.24 + i * 0.033).clamp(0.0, 0.75);
                            final end = (start + 0.36).clamp(0.0, 1.0);
                            return AnimatedBuilder(
                              animation: _enterCtrl,
                              builder: (context, child) {
                                final t = Interval(
                                  start,
                                  end,
                                  curve: Curves.easeOutCubic,
                                ).transform(_enterCtrl.value);
                                return Opacity(
                                  opacity: t.clamp(0.0, 1.0),
                                  child: Transform.translate(
                                    offset: Offset(0, 22.0 * (1.0 - t)),
                                    child: child,
                                  ),
                                );
                              },
                              child: tile,
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoriesAndSearchDelegate extends SliverPersistentHeaderDelegate {
  _StoriesAndSearchDelegate({
    required this.colors,
    required this.onlineChats,
    required this.searchCtrl,
    required this.searchFocus,
    required this.onSearchChanged,
    required this.onOpenChat,
    required this.storiesHeight,
    required this.enterAnimation,
  });

  final LafzioColors colors;
  final List<ChatPreview> onlineChats;
  final TextEditingController searchCtrl;
  final FocusNode searchFocus;
  final VoidCallback onSearchChanged;
  final ValueChanged<ChatPreview> onOpenChat;
  final double storiesHeight;
  final Animation<double> enterAnimation;

  static const double _searchStripHeight = 68.0; // 12 top + 44 pill + 12 bottom

  @override
  double get minExtent => _searchStripHeight;

  @override
  double get maxExtent =>
      onlineChats.isNotEmpty ? storiesHeight + _searchStripHeight : _searchStripHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final c = colors;
    final span = maxExtent - minExtent;
    final p = span > 0 ? (shrinkOffset / span).clamp(0.0, 1.0) : 0.0;
    final storiesVisibleHeight =
        onlineChats.isNotEmpty ? (storiesHeight * (1.0 - p)).clamp(0.0, storiesHeight) : 0.0;
    final storiesOpacity = (1.0 - p * 1.45).clamp(0.0, 1.0);
    final storiesScale = 1.0 - 0.14 * p;
    final bgAlpha = (overlapsContent || p > 0.02)
        ? (p * 4.0).clamp(0.0, 1.0)
        : 0.0;

    return ClipRect(
      child: Container(
        color: bgAlpha > 0 ? c.bg.withValues(alpha: bgAlpha) : Colors.transparent,
        child: Column(
          children: [
            if (onlineChats.isNotEmpty)
              SizedBox(
                height: storiesVisibleHeight,
                child: ClipRect(
                  child: OverflowBox(
                    minHeight: storiesHeight,
                    maxHeight: storiesHeight,
                    alignment: Alignment.topCenter,
                    child: Opacity(
                      opacity: storiesOpacity,
                      child: Transform.translate(
                        offset: Offset(0, -18.0 * p),
                        child: Transform.scale(
                          scale: storiesScale,
                          alignment: Alignment.topCenter,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                            scrollDirection: Axis.horizontal,
                            itemCount: onlineChats.length.clamp(0, 8),
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 14),
                            itemBuilder: (_, i) {
                              final chat = onlineChats[i];
                              final story = StoryAvatar(
                                name: chat.peerName,
                                paletteIndex: chat.paletteIndex,
                                avatarUrl: chat.peerAvatarUrl,
                                onTap: () => onOpenChat(chat),
                              );
                              if (i >= 6 || enterAnimation.isCompleted) {
                                return story;
                              }
                              final start = (0.17 + i * 0.048).clamp(0.0, 0.7);
                              final end = (start + 0.39).clamp(0.0, 1.0);
                              return AnimatedBuilder(
                                animation: enterAnimation,
                                builder: (context, child) {
                                  final t = Interval(
                                    start,
                                    end,
                                    curve: Curves.easeOutBack,
                                  ).transform(enterAnimation.value);
                                  return Opacity(
                                    opacity: t.clamp(0.0, 1.0),
                                    child: Transform.translate(
                                      offset: Offset(0, 12.0 * (1.0 - t)),
                                      child: Transform.scale(
                                        scale: 0.55 + 0.45 * t,
                                        child: child,
                                      ),
                                    ),
                                  );
                                },
                                child: story,
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // Pill search bar stays pinned below the collapsing live circles
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: c.searchBg,
                  borderRadius: BorderRadius.circular(22),
                  border: searchFocus.hasFocus
                      ? Border.all(color: c.accent, width: 2)
                      : null,
                  boxShadow: searchFocus.hasFocus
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
                        controller: searchCtrl,
                        focusNode: searchFocus,
                        onChanged: (_) => onSearchChanged(),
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
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StoriesAndSearchDelegate oldDelegate) {
    return oldDelegate.colors != colors ||
        oldDelegate.onlineChats.length != onlineChats.length ||
        !listEquals(
          oldDelegate.onlineChats.map((e) => e.peerId).toList(),
          onlineChats.map((e) => e.peerId).toList(),
        ) ||
        oldDelegate.searchFocus.hasFocus != searchFocus.hasFocus ||
        oldDelegate.searchCtrl.text != searchCtrl.text;
  }
}

class _MiniStoryStack extends StatelessWidget {
  const _MiniStoryStack({
    required this.chats,
    required this.progress,
  });

  final List<ChatPreview> chats;
  final double progress;

  @override
  Widget build(BuildContext context) {
    if (chats.isEmpty) return const SizedBox.shrink();
    const size = 36.0;
    final step = 14.0 + 11.0 * progress; // spreads smoothly to -11px overlap
    final stackOpacity = ((progress - 0.15) / 0.6).clamp(0.0, 1.0);
    if (stackOpacity <= 0.0) return const SizedBox.shrink();

    return Semantics(
      button: true,
      label: 'Show live users',
      excludeSemantics: true,
      child: Opacity(
        opacity: stackOpacity,
        child: Transform.translate(
          offset: Offset(0, 8.0 * (1.0 - progress)),
          child: SizedBox(
            width: size + (chats.length - 1) * step,
            height: size,
            child: Stack(
              children: [
                for (var i = 0; i < chats.length; i++)
                  Positioned(
                    left: i * step,
                    child: Transform.scale(
                      scale: (0.45 + 0.55 * ((progress - i * 0.1) / 0.7).clamp(0.0, 1.0)),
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
                  ),
              ],
            ),
          ),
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
