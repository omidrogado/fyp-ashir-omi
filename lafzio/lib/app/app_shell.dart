import 'dart:async';
import 'package:flutter/material.dart';
import '../core/services/display_settings.dart';
import '../core/services/local_db_service.dart';
import '../core/services/notification_service.dart';
import '../core/services/sound_service.dart';
import '../core/services/supabase_service.dart';
import '../core/theme/app_colors.dart';
import '../core/widgets/bottom_nav_bar.dart';
import '../features/auth/auth_controller.dart';
import '../features/call/call_service.dart';
import '../features/call/screens/call_screen.dart';
import '../features/call/screens/calls_screen.dart';
import '../features/call/screens/incoming_call_screen.dart';
import '../features/chats/chats_repository.dart';
import '../features/chats/models/chat_preview.dart';
import '../features/chats/screens/chats_screen.dart';
import '../features/conversation/conversation_repository.dart';
import '../features/conversation/screens/conversation_screen.dart';
import '../features/danger_alerts/danger_alert_service.dart';
import '../features/help/screens/help_screen.dart';
import '../features/profile/screens/edit_profile_screen.dart';
import '../features/profile/screens/me_screen.dart';
import '../features/profile/screens/sound_alerts_screen.dart';
import '../features/profile/screens/theme_display_screen.dart';
import '../features/signs/screens/my_signs_screen.dart';
import '../features/translate/screens/translate_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Main 5-tab application shell matching `lafzio-ui.html`.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.auth,
    required this.callService,
    required this.dangerService,
    required this.displaySettings,
    required this.onLoggedOut,
  });

  final AuthController auth;
  final CallService callService;
  final DangerAlertService dangerService;
  final DisplaySettings displaySettings;
  final VoidCallback onLoggedOut;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _tab = 0;
  int _unreadChatsCount = 0;
  late final ChatsRepository _chatsRepo = ChatsRepository(LocalDbService.instance);
  late final ConversationRepository _convRepo =
      ConversationRepository(LocalDbService.instance);
  StreamSubscription<IncomingCallInvite>? _incomingSub;
  StreamSubscription<String>? _ringCancelledSub;
  StreamSubscription<List<Map<String, dynamic>>>? _msgSub;
  final ValueNotifier<Set<String>> _onlineUserIds = ValueNotifier({});
  RealtimeChannel? _presenceChannel;
  final Set<String> _knownMessageIds = {};
  bool _initialMessagesLoaded = false;
  String? _openChatId;
  bool _inForeground = true;
  String? _showingIncomingCallId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final uid = widget.auth.currentUser?.id;
    if (uid != null) {
      widget.callService.listenForIncomingCalls(uid);
      _incomingSub = widget.callService.incomingCalls.listen(_onIncomingCall);
      _ringCancelledSub =
          widget.callService.ringingCancelled.listen((cancelledId) {
        if (mounted && _showingIncomingCallId == cancelledId) {
          _showingIncomingCallId = null;
          Navigator.of(context).maybePop();
        }
      });
      _listenForIncomingMessages(uid);
      _startPresence(uid);
    }
  }

  void _startPresence(String myUserId) {
    if (!SupabaseService.isReady) return;
    final channel = SupabaseService.client.channel(
      'lafzio:presence',
      opts: RealtimeChannelConfig(key: myUserId),
    );
    _presenceChannel = channel;
    channel.onPresenceSync((_) {
      final online = <String>{};
      for (final state in channel.presenceState()) {
        if (state.presences.isNotEmpty && state.key.isNotEmpty) {
          online.add(state.key);
        }
        for (final p in state.presences) {
          final uid = p.payload['user_id']?.toString();
          if (uid != null && uid.isNotEmpty) online.add(uid);
        }
      }
      online.remove(myUserId);
      _onlineUserIds.value = online;
    }).subscribe((status, _) {
      if (status == RealtimeSubscribeStatus.subscribed && _inForeground) {
        channel.track({'user_id': myUserId});
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inForeground = state == AppLifecycleState.resumed;
    final channel = _presenceChannel;
    final uid = widget.auth.currentUser?.id;
    if (channel == null || uid == null) return;
    if (_inForeground) {
      channel.track({'user_id': uid});
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      channel.untrack();
    }
  }

  void _listenForIncomingMessages(String myUserId) {
    if (!SupabaseService.isReady) return;
    _msgSub = SupabaseService.client
        .from('messages')
        .stream(primaryKey: ['id'])
        .order('created_at')
        .listen((rows) async {
          if (!_initialMessagesLoaded) {
            for (final r in rows) {
              _knownMessageIds.add(r['id'].toString());
              if (r['sender_id'] != myUserId && r['status'] == 'sent') {
                _convRepo.markDelivered(r['id'].toString());
              }
            }
            _initialMessagesLoaded = true;
            return;
          }
          for (final r in rows) {
            final id = r['id'].toString();
            if (!_knownMessageIds.add(id)) continue;
            if (r['sender_id'] == myUserId) continue;

            final chatId = r['chat_id'] as String? ?? '';
            final text = r['text'] as String? ?? 'New message';

            if (_inForeground && _openChatId == chatId) {
              SoundService.playMessageTone();
            } else {
              if (r['status'] == 'sent') {
                _convRepo.markDelivered(id);
              }
              final senderName = await _resolveSenderName(chatId);
              NotificationService.instance.showMessageNotification(
                senderName: senderName,
                body: text,
              );
            }
          }
        });
  }

  Future<String> _resolveSenderName(String chatId) async {
    final chats = await LocalDbService.instance.getChats();
    for (final c in chats) {
      if (c.chatId == chatId) return c.peerName;
    }
    return 'New message';
  }

  void _onIncomingCall(IncomingCallInvite invite) {
    if (!mounted || _showingIncomingCallId != null) return;
    _showingIncomingCallId = invite.callId;
    final uid = widget.auth.currentUser?.id ?? '';
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (incomingCtx) => IncomingCallScreen(
          callerName: invite.callerName,
          onDecline: () async {
            _showingIncomingCallId = null;
            if (incomingCtx.mounted) Navigator.of(incomingCtx).pop();
            await widget.callService.declineIncomingCall(invite.callId);
          },
          onAccept: () {
            _showingIncomingCallId = null;
            Navigator.of(incomingCtx).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => CallScreen(
                  callService: widget.callService,
                  dangerService: widget.dangerService,
                ),
              ),
            );
            unawaited(
              widget.callService.acceptIncomingCall(
                invite: invite,
                myUserId: uid,
              ),
            );
          },
        ),
      ),
    ).whenComplete(() {
      if (_showingIncomingCallId == invite.callId) {
        _showingIncomingCallId = null;
      }
    });
  }

  Future<void> _startVideoCall(String peerId, String peerName) async {
    final user = widget.auth.currentUser;
    if (user == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CallScreen(
          callService: widget.callService,
          dangerService: widget.dangerService,
        ),
      ),
    );
    unawaited(
      widget.callService.startOutgoingCall(
        myUserId: user.id,
        myName: user.name,
        peerId: peerId,
        peerName: peerName,
      ),
    );
  }

  Future<void> _openConversation(ChatPreview chat) async {
    _openChatId = chat.chatId;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationScreen(
          chat: chat,
          auth: widget.auth,
          repo: _convRepo,
          onStartVideoCall: () => _startVideoCall(chat.peerId, chat.peerName),
        ),
      ),
    );
    _openChatId = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _msgSub?.cancel();
    _incomingSub?.cancel();
    _ringCancelledSub?.cancel();
    final ch = _presenceChannel;
    if (ch != null && SupabaseService.isReady) {
      ch.untrack();
      SupabaseService.client.removeChannel(ch);
    }
    _onlineUserIds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: _tab == 4 ? c.bgGrouped : c.bg,
      body: Stack(
        children: [
          IndexedStack(
            index: _tab,
            children: [
              ChatsScreen(
                auth: widget.auth,
                repo: _chatsRepo,
                onlineUserIds: _onlineUserIds,
                onOpenChat: _openConversation,
                onUnreadCountChanged: (count) {
                  if (mounted && _unreadChatsCount != count) {
                    setState(() => _unreadChatsCount = count);
                  }
                },
              ),
              CallsScreen(
                db: LocalDbService.instance,
                onCallPeer: _startVideoCall,
              ),
              const MySignsScreen(),
              const TranslateScreen(),
              MeScreen(
                auth: widget.auth,
                dangerService: widget.dangerService,
                onOpenProfile: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => EditProfileScreen(auth: widget.auth),
                  ),
                ),
                onOpenSoundAlerts: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SoundAlertsScreen(
                      dangerService: widget.dangerService,
                    ),
                  ),
                ),
                onOpenThemeDisplay: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ThemeDisplayScreen(
                      displaySettings: widget.displaySettings,
                    ),
                  ),
                ),
                onOpenHelp: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => HelpScreen(auth: widget.auth),
                  ),
                ),
                onLogout: () async {
                  await _presenceChannel?.untrack();
                  await widget.auth.logout();
                  widget.onLoggedOut();
                },
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: LafzioBottomNavBar(
              currentIndex: _tab,
              chatsBadgeCount: _unreadChatsCount,
              onTap: (i) => setState(() => _tab = i),
            ),
          ),
        ],
      ),
    );
  }
}
