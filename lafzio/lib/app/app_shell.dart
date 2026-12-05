import 'dart:async';
import 'package:flutter/material.dart';
import '../core/services/local_db_service.dart';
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
import '../features/profile/screens/me_screen.dart';
import '../features/profile/screens/settings_screen.dart';
import '../features/signs/screens/my_signs_screen.dart';
import '../features/translate/screens/translate_screen.dart';

/// Main 5-tab application shell matching `lafzio-ui.html`.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.auth,
    required this.callService,
    required this.dangerService,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onLoggedOut,
  });

  final AuthController auth;
  final CallService callService;
  final DangerAlertService dangerService;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final VoidCallback onLoggedOut;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;
  late final ChatsRepository _chatsRepo = ChatsRepository(LocalDbService.instance);
  late final ConversationRepository _convRepo =
      ConversationRepository(LocalDbService.instance);
  StreamSubscription<IncomingCallInvite>? _incomingSub;

  @override
  void initState() {
    super.initState();
    final uid = widget.auth.currentUser?.id;
    if (uid != null) {
      widget.callService.listenForIncomingCalls(uid);
      _incomingSub = widget.callService.incomingCalls.listen(_onIncomingCall);
    }
  }

  void _onIncomingCall(IncomingCallInvite invite) {
    if (!mounted) return;
    final uid = widget.auth.currentUser?.id ?? '';
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => IncomingCallScreen(
          callerName: invite.callerName,
          onDecline: () async {
            await widget.callService.declineIncomingCall(invite.callId);
            if (mounted) Navigator.of(context).pop();
          },
          onAccept: () async {
            Navigator.of(context).pop();
            await widget.callService.acceptIncomingCall(
              invite: invite,
              myUserId: uid,
            );
            if (!mounted) return;
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CallScreen(
                  callService: widget.callService,
                  dangerService: widget.dangerService,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _startVideoCall(String peerId, String peerName) async {
    final user = widget.auth.currentUser;
    if (user == null) return;
    await widget.callService.startOutgoingCall(
      myUserId: user.id,
      myName: user.name,
      peerId: peerId,
      peerName: peerName,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CallScreen(
          callService: widget.callService,
          dangerService: widget.dangerService,
        ),
      ),
    );
  }

  void _openConversation(ChatPreview chat) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationScreen(
          chat: chat,
          auth: widget.auth,
          repo: _convRepo,
          onStartVideoCall: () => _startVideoCall(chat.peerId, chat.peerName),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _incomingSub?.cancel();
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
                onOpenChat: _openConversation,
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
                onOpenSoundAndTheme: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SettingsScreen(
                      dangerService: widget.dangerService,
                      themeMode: widget.themeMode,
                      onThemeModeChanged: widget.onThemeModeChanged,
                    ),
                  ),
                ),
                onOpenHelp: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => HelpScreen(auth: widget.auth),
                  ),
                ),
                onLogout: () async {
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
              onTap: (i) => setState(() => _tab = i),
            ),
          ),
        ],
      ),
    );
  }
}
