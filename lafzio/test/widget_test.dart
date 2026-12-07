import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lafzio/app/app.dart';
import 'package:lafzio/core/constants/app_constants.dart';
import 'package:lafzio/core/services/display_settings.dart';
import 'package:lafzio/core/services/local_db_service.dart';
import 'package:lafzio/core/services/permission_service.dart';
import 'package:lafzio/core/theme/app_theme.dart';
import 'package:lafzio/core/widgets/app_avatar.dart';
import 'package:lafzio/core/widgets/bottom_nav_bar.dart';
import 'package:lafzio/features/auth/auth_controller.dart';
import 'package:lafzio/features/auth/auth_repository.dart';
import 'package:lafzio/features/chats/chats_repository.dart';
import 'package:lafzio/features/chats/models/chat_preview.dart';
import 'package:lafzio/features/chats/screens/chats_screen.dart';
import 'package:lafzio/features/chats/widgets/story_avatar.dart';
import 'package:lafzio/features/danger_alerts/danger_alert_service.dart';
import 'package:lafzio/features/onboarding/screens/login_screen.dart';
import 'package:lafzio/features/profile/screens/edit_profile_screen.dart';
import 'package:lafzio/features/profile/screens/me_screen.dart';
import 'package:lafzio/features/profile/screens/sound_alerts_screen.dart';
import 'package:lafzio/features/profile/screens/theme_display_screen.dart';
import 'package:lafzio/ml/danger_sound_classifier.dart';
import 'package:lafzio/ml/stubs/fake_danger_classifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('phoneToAuthEmail normalizes Pakistani phone numbers', () {
    expect(
      AppConstants.phoneToAuthEmail('+92 300 1234567'),
      'u923001234567@lafzio.app',
    );
  });

  testWidgets('LafzioApp renders Get Started screen when logged out', (tester) async {
    final auth = AuthController(AuthRepository());
    final danger = DangerAlertService(
      classifier: FakeDangerClassifier(),
      onNotify: ({required title, required body}) async {},
    );

    await tester.pumpWidget(
      LafzioApp(
        auth: auth,
        dangerService: danger,
        skipSplash: true,
      ),
    );
    await tester.pump();

    expect(find.text('Lafzio'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
  });

  test('DangerAlertService records simulated hazards and triggers notify', () async {
    String? notifiedTitle;
    final service = DangerAlertService(
      classifier: FakeDangerClassifier(),
      onNotify: ({required title, required body}) async {
        notifiedTitle = title;
      },
    );

    service.simulateHazard(DangerType.siren);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(service.activeAlert?.type, DangerType.siren);
    expect(notifiedTitle, contains('Siren'));
    expect(service.history.length, 1);
    service.dispose();
  });

  testWidgets('Redesigned LoginScreen renders cleanly without overflow', (tester) async {
    final auth = AuthController(AuthRepository());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: LoginScreen(
          auth: auth,
          onSuccess: () {},
          onCreateAccount: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('PK +92'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.textContaining('Create an account'), findsOneWidget);
  });

  testWidgets('Redesigned ChatsScreen renders wordmark, live circles, search, and collapses on scroll', (tester) async {
    final auth = AuthController(AuthRepository());
    final fakeChats = List.generate(
      10,
      (i) => ChatPreview(
        chatId: 'c$i',
        peerId: 'p$i',
        peerName: 'Friend $i',
        peerUsername: 'friend_$i',
        lastMessage: 'Hello message $i',
        updatedAt: DateTime.now().subtract(Duration(minutes: i)),
        unreadCount: i < 2 ? 1 : 0,
        paletteIndex: i,
      ),
    );
    final repo = _FakeChatsRepository(fakeChats);
    final onlineUsers = ValueNotifier<Set<String>>({});
    int? reportedUnread;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          bottomNavigationBar: LafzioBottomNavBar(
            currentIndex: 0,
            chatsBadgeCount: 2,
            onTap: (_) {},
          ),
          body: ChatsScreen(
            auth: auth,
            repo: repo,
            onlineUserIds: onlineUsers,
            onOpenChat: (_) {},
            onUnreadCountChanged: (n) => reportedUnread = n,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Lafzio'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Friend 0'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(reportedUnread, 2);
    // No live circles shown when nobody is online
    expect(find.byType(StoryAvatar), findsNothing);

    // Bring two peers online and verify only online peers appear as live circles
    onlineUsers.value = {'p0', 'p1'};
    await tester.pumpAndSettle();
    expect(find.byType(StoryAvatar), findsNWidgets(2));

    // Drag chat list up continuously to collapse stories into top mini stack
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -180));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Show live users'), findsOneWidget);

    // Tap mini stack to smoothly scroll back to top and restore big circles
    await tester.tap(find.bySemanticsLabel('Show live users'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Show live users'), findsNothing);
    expect(find.byType(StoryAvatar), findsNWidgets(2));
    onlineUsers.dispose();
  });

  testWidgets('Redesigned SoundAlertsScreen renders status and toggles background detection', (tester) async {
    final danger = DangerAlertService(
      classifier: FakeDangerClassifier(),
      permissionService: _DeniedPermissionService(),
      onNotify: ({required title, required body}) async {},
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: SoundAlertsScreen(dangerService: danger),
      ),
    );
    await tester.pump();

    expect(find.text('Sound Alerts'), findsOneWidget);
    expect(find.text('Background detection'), findsOneWidget);
    expect(find.text('Paused outside calls'), findsOneWidget);
    expect(find.text('Always on'), findsOneWidget);
    expect(find.text('No dangerous sounds detected yet.'), findsOneWidget);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pump();

    expect(danger.backgroundEnabled, isTrue);
    danger.dispose();
  });

  testWidgets('Redesigned ThemeDisplayScreen renders preview, switches theme and updates text size', (tester) async {
    final display = DisplaySettings();

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: display,
        builder: (_, __) => MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: display.themeMode,
          home: ThemeDisplayScreen(displaySettings: display),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Theme & Display'), findsOneWidget);
    expect(find.text('Sara'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Default'), 200);
    expect(find.text('Default'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Dark'), -200);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(display.themeMode, ThemeMode.dark);

    await display.setTextScale(1.25);
    await tester.scrollUntilVisible(find.text('Largest'), 200);
    expect(find.text('Largest'), findsOneWidget);
    display.dispose();
  });

  testWidgets('Redesigned MeScreen and EditProfileScreen open photo sheet and keep Username/Phone read-only', (tester) async {
    final auth = AuthController(AuthRepository())
      ..draftName = 'Ashir Bin Hamid'
      ..draftUsername = 'ashirbinhamid'
      ..draftPhone = '+92 332 2194843'
      ..draftPassword = 'password123'
      ..draftRole = UserRole.hearing;
    await auth.completeRegistration();

    final danger = DangerAlertService(
      classifier: FakeDangerClassifier(),
      permissionService: _DeniedPermissionService(),
      onNotify: ({required title, required body}) async {},
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: MeScreen(
            auth: auth,
            dangerService: danger,
            onOpenProfile: () {},
            onOpenSoundAlerts: () {},
            onOpenThemeDisplay: () {},
            onOpenHelp: () {},
            onLogout: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Ashir Bin Hamid'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: EditProfileScreen(auth: auth),
      ),
    );
    await tester.pump();

    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Set about'), findsOneWidget);
    expect(find.text('@ashirbinhamid'), findsOneWidget);
    expect(find.text('+92 332 2194843'), findsOneWidget);
    // Only Name and About have edit pencil icons (Username and Phone are read-only)
    expect(find.byIcon(Icons.edit_outlined), findsNWidgets(2));

    await tester.tap(find.byType(ProfileRingAvatar));
    await tester.pumpAndSettle();

    expect(find.text('Profile photo'), findsOneWidget);
    expect(find.text('Choose from gallery'), findsOneWidget);
    expect(find.text('Take a photo'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: AppAvatar(
            name: 'Ashir',
            avatarUrl:
                'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    danger.dispose();
  });
}

class _DeniedPermissionService extends PermissionService {
  @override
  Future<bool> hasMicrophonePermission() async => false;

  @override
  Future<bool> requestMicrophonePermission() async => false;
}

class _FakeChatsRepository extends ChatsRepository {
  _FakeChatsRepository(this._chats) : super(LocalDbService.instance);
  final List<ChatPreview> _chats;

  @override
  Future<List<ChatPreview>> loadCachedChats() async => _chats;

  @override
  Future<List<ChatPreview>> syncRemoteChats(String myUserId) async => _chats;

  @override
  Future<void> markRead(String chatId) async {}
}
