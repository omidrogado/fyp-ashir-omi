import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lafzio/app/app.dart';
import 'package:lafzio/core/constants/app_constants.dart';
import 'package:lafzio/core/services/display_settings.dart';
import 'package:lafzio/core/services/local_db_service.dart';
import 'package:lafzio/core/services/permission_service.dart';
import 'package:lafzio/core/services/push_service.dart';
import 'package:lafzio/core/theme/app_colors.dart';
import 'package:lafzio/core/theme/app_theme.dart';
import 'package:lafzio/core/widgets/app_avatar.dart';
import 'package:lafzio/core/widgets/bottom_nav_bar.dart';
import 'package:lafzio/core/widgets/glass_button.dart';
import 'package:lafzio/core/widgets/lafzi_mascot.dart';
import 'package:lafzio/core/widgets/message_bubble.dart';
import 'package:lafzio/features/auth/auth_controller.dart';
import 'package:lafzio/features/auth/auth_repository.dart';
import 'package:lafzio/features/call/models/call_record.dart';
import 'package:lafzio/features/call/screens/calls_screen.dart';
import 'package:lafzio/features/call/screens/incoming_call_screen.dart';
import 'package:lafzio/features/chats/chats_repository.dart';
import 'package:lafzio/features/chats/models/chat_preview.dart';
import 'package:lafzio/features/chats/screens/chats_screen.dart';
import 'package:lafzio/features/chats/widgets/story_avatar.dart';
import 'package:lafzio/features/conversation/conversation_repository.dart';
import 'package:lafzio/features/conversation/models/message.dart';
import 'package:lafzio/features/conversation/screens/conversation_screen.dart';
import 'package:lafzio/features/conversation/widgets/attachment_sheet.dart';
import 'package:lafzio/features/conversation/widgets/message_input.dart';
import 'package:lafzio/features/danger_alerts/danger_alert_service.dart';
import 'package:lafzio/features/danger_alerts/danger_lock_alert_screen.dart';
import 'package:lafzio/features/danger_alerts/pcm_danger_detector.dart';
import 'package:lafzio/features/onboarding/screens/login_screen.dart';
import 'package:lafzio/features/onboarding/screens/permissions_screen.dart';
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

    final pkRect = tester.getRect(find.text('PK +92'));
    final phoneFieldFinder = find.byType(TextField).first;
    final phoneFieldRect = tester.getRect(phoneFieldFinder);
    final labelRect = tester.getRect(find.text('Phone number'));
    expect((pkRect.center.dy - phoneFieldRect.center.dy).abs(), lessThan(4.0));
    expect(pkRect.top, greaterThan(labelRect.top));

    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    final mascot = tester.widget<LafziMascot>(find.byType(LafziMascot));
    expect(mascot.closeEyes, isFalse);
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

  test('PushService handles missing Firebase config gracefully in test environment', () async {
    await PushService.instance.init();
    expect(PushService.instance.isReady, isFalse);
    expect(await PushService.instance.consumePendingCallAction(), isNull);
    final parsed = CallPushAction.fromMap({
      'action': 'answer',
      'call_id': 'call_1',
      'caller_id': 'u_1',
      'caller_name': 'Mom',
    });
    expect(parsed.action, 'answer');
    expect(parsed.callId, 'call_1');
    expect(parsed.callerName, 'Mom');
    await PushService.instance.sendPush(recipientId: 'peer_1', type: 'message');
  });

  testWidgets('IncomingCallScreen displays caller profile avatar image', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: IncomingCallScreen(
          callerName: 'Mom',
          callerAvatarUrl:
              'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
          onAccept: () {},
          onDecline: () {},
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Mom'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('PermissionsScreen displays lock-screen calls and background rows', (tester) async {
    final auth = AuthController(_FakeAuthRepository());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PermissionsScreen(
          auth: auth,
          isOnboarding: false,
          onComplete: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Allow a few things'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Microphone'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Lock-screen calls'), findsOneWidget);
    expect(find.text('Unrestricted background'), findsOneWidget);
    expect(find.text('Open App Settings'), findsNothing);
    expect(find.text('Skip for now'), findsOneWidget);
  });

  testWidgets('LafzioApp routes to PermissionsScreen right after login', (tester) async {
    expect(await PermissionService.areAllCorePermissionsGranted(), isFalse);
    final auth = AuthController(_FakeAuthRepository());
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

    await tester.tap(find.text('I already have an account'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.enterText(find.byType(TextField).at(0), '3001234567');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    expect(auth.isLoggedIn, isTrue, reason: 'auth error: ${auth.error}');
    expect(find.text('Welcome back'), findsNothing);
    expect(find.text('Allow a few things'), findsOneWidget);
    expect(find.text('Lock-screen calls'), findsOneWidget);
    expect(find.text('Skip for now'), findsOneWidget);
    danger.dispose();
  });

  test('PcmDangerDetector processes PCM16 window and respects cooldown', () async {
    final detected = <DangerDetection>[];
    final fake = FakeDangerClassifier()..queueFakeHazard(DangerType.fireAlarm);
    final detector = PcmDangerDetector(
      classifier: fake,
      onDetected: detected.add,
    );
    await detector.initialize();

    final pcm = ByteData(PcmDangerDetector.windowSize * 2);
    for (int i = 0; i < PcmDangerDetector.windowSize; i++) {
      pcm.setInt16(i * 2, i.isEven ? 20000 : -20000, Endian.little);
    }
    detector.processPcm16(pcm.buffer.asUint8List());
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(detector.currentAudioLevel, greaterThan(0.5));
    expect(detected.length, 1);
    expect(detected.first.type, DangerType.fireAlarm);

    // Same hazard within 4s cooldown should be suppressed
    fake.queueFakeHazard(DangerType.fireAlarm);
    detector.processPcm16(
      pcm.buffer.asUint8List(0, PcmDangerDetector.hopSize * 2),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(detected.length, 1);
  });

  testWidgets('DangerLockAlertScreen displays hazard details and dismisses', (tester) async {
    bool dismissed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: DangerLockAlertScreen(
          detection: DangerDetection(
            type: DangerType.siren,
            rawLabel: 'Police Siren',
            confidence: 0.91,
            timestamp: DateTime(2026, 1, 1, 12, 0),
          ),
          onDismiss: () => dismissed = true,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('SIREN DETECTED'), findsOneWidget);
    expect(find.text('Police Siren · Strong match'), findsOneWidget);
    expect(find.textContaining('Check your surroundings.'), findsOneWidget);
    expect(
      DangerDetection(
        type: DangerType.carHorn,
        rawLabel: 'Vehicle Horn',
        confidence: 0.42,
        timestamp: DateTime(2026, 1, 1, 12, 0),
      ).matchStrengthLabel,
      'Possible match',
    );
    await tester.tap(find.text('Dismiss Alert'));
    await tester.pump();
    expect(dismissed, isTrue);
  });

  testWidgets('CallsScreen shows all call types with icons and peer avatars', (tester) async {
    const pngDataUrl =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
    final db = _FakeCallDb(
      calls: [
        CallRecord(
          id: 'c1',
          peerId: 'p1',
          peerName: 'Umar',
          direction: CallDirection.incoming,
          startedAt: DateTime(2026, 12, 16, 18, 0),
          duration: const Duration(seconds: 65),
          peerAvatarUrl: pngDataUrl,
        ),
        CallRecord(
          id: 'c2',
          peerId: 'p2',
          peerName: 'Sara',
          direction: CallDirection.outgoing,
          startedAt: DateTime(2026, 12, 16, 17, 30),
        ),
        CallRecord(
          id: 'c3',
          peerId: 'p1',
          peerName: 'Umar',
          direction: CallDirection.missed,
          startedAt: DateTime(2026, 12, 16, 17, 0),
        ),
        CallRecord(
          id: 'c4',
          peerId: 'p2',
          peerName: 'Sara',
          direction: CallDirection.declined,
          startedAt: DateTime(2026, 12, 16, 16, 30),
        ),
      ],
      avatarsByPeer: {'p1': pngDataUrl},
    );

    final roundTripped = CallRecord.fromMap(
      CallRecord(
        id: 'c5',
        peerId: 'p3',
        peerName: 'Ali',
        direction: CallDirection.declined,
        startedAt: DateTime(2026, 12, 16, 15, 0),
        peerAvatarUrl: pngDataUrl,
      ).toMap(),
    );
    expect(roundTripped.direction, CallDirection.declined);
    expect(roundTripped.peerAvatarUrl, pngDataUrl);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: CallsScreen(db: db, onCallPeer: (_, __) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.call_received_rounded), findsOneWidget);
    expect(find.byIcon(Icons.call_made_rounded), findsOneWidget);
    expect(find.byIcon(Icons.call_missed_rounded), findsOneWidget);
    expect(find.byIcon(Icons.call_missed_outgoing_rounded), findsOneWidget);
    expect(find.textContaining('Incoming'), findsOneWidget);
    expect(find.textContaining('1m 5s'), findsOneWidget);
    expect(find.textContaining('Missed'), findsOneWidget);
    expect(find.textContaining('Declined'), findsOneWidget);
    // Two Umar rows hydrated with avatar image (direct + backfilled from chat cache)
    expect(find.byType(Image), findsNWidgets(2));
  });

  testWidgets('MessageInput paperclip opens 3-option AttachmentSheet without removed actions or HD', (tester) async {
    final msgRoundTrip = ChatMessage.fromMap(
      ChatMessage(
        id: 'm1',
        chatId: 'c1',
        senderId: 'u1',
        text: '',
        createdAt: DateTime(2026, 12, 16, 20, 0),
        mediaType: MessageMediaType.document,
        mediaUrl: 'https://example.com/notes.pdf',
        mediaName: 'notes.pdf',
      ).toMap(),
    );
    expect(msgRoundTrip.mediaType, MessageMediaType.document);
    expect(msgRoundTrip.previewLabel, 'notes.pdf');

    final ctrl = TextEditingController();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: MessageBubble(
                  text: '',
                  isMine: true,
                  mediaType: MessageMediaType.document,
                  mediaUrl: 'https://example.com/notes.pdf',
                  mediaName: 'notes.pdf',
                ),
              ),
              Builder(
                builder: (ctx) => MessageInput(
                  controller: ctrl,
                  onSend: () {},
                  onAttachTap: () => AttachmentSheet.show(
                    ctx,
                    onPicked: (_) {},
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('notes.pdf'), findsOneWidget);
    expect(find.byIcon(Icons.attach_file_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.attach_file_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Gallery'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Document'), findsOneWidget);
    expect(find.text('Location'), findsNothing);
    expect(find.text('Contact'), findsNothing);
    expect(find.text('Poll'), findsNothing);
    expect(find.text('Event'), findsNothing);
    expect(find.text('AI images'), findsNothing);
    expect(find.text('HD'), findsNothing);
    expect(find.text('Recents'), findsOneWidget);

    ctrl.dispose();
  });

  testWidgets('Video MessageBubble displays thumbnail preview and duration badge', (tester) async {
    const pngBytesBase64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
    final thumbBytes = UriData.parse('data:image/png;base64,$pngBytesBase64')
        .contentAsBytes();

    final videoMsg = ChatMessage(
      id: 'vid_1',
      chatId: 'c1',
      senderId: 'u1',
      text: '',
      createdAt: DateTime(2026, 12, 16, 20, 46),
      mediaType: MessageMediaType.video,
      mediaUrl: 'https://example.com/clip.mp4',
      mediaName: 'clip.mp4|dur:19',
    );
    expect(videoMsg.displayMediaName, 'clip.mp4');
    expect(videoMsg.mediaDurationSecs, 19);
    expect(videoMsg.videoThumbnailUrl, 'https://example.com/clip.mp4.thumb.jpg');

    MessageBubble.cachePreviewBytes(videoMsg.id, thumbBytes);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: MessageBubble(
            messageId: videoMsg.id,
            text: videoMsg.text,
            isMine: true,
            mediaType: videoMsg.mediaType,
            mediaUrl: videoMsg.mediaUrl,
            mediaName: videoMsg.displayMediaName,
            durationSecs: videoMsg.mediaDurationSecs,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.text('0:19'), findsOneWidget);
    expect(find.text('clip.mp4'), findsNothing);
  });

  testWidgets('AttachmentSheet supports numbered group selection and caption send', (tester) async {
    const pngBytesBase64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
    final sampleBytes = UriData.parse('data:image/png;base64,$pngBytesBase64')
        .contentAsBytes();
    List<PickedAttachment> sentBatch = [];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => AttachmentSheet.show(
                  ctx,
                  debugGalleryItems: [
                    DebugGalleryItem(id: 'g1', bytes: sampleBytes),
                    DebugGalleryItem(
                      id: 'g2',
                      bytes: sampleBytes,
                      isVideo: true,
                      durationSecs: 13,
                    ),
                    DebugGalleryItem(id: 'g3', bytes: sampleBytes),
                  ],
                  onPicked: (batch) => sentBatch = batch,
                ),
                child: const Text('Open Sheet'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    final thumbs = find.descendant(
      of: find.byType(SliverGrid),
      matching: find.byType(GestureDetector),
    );
    expect(thumbs, findsNWidgets(3));

    await tester.tap(thumbs.at(0));
    await tester.tap(thumbs.at(1));
    await tester.tap(thumbs.at(2));
    await tester.pumpAndSettle();

    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsNWidgets(2)); // tile badge 3 + send pill count 3
    expect(find.text('Add a caption...'), findsOneWidget);

    // Unselect middle item and confirm renumbering to 1, 2
    await tester.ensureVisible(thumbs.at(1));
    await tester.pumpAndSettle();
    await tester.tap(thumbs.at(1));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsNothing);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsNWidgets(2)); // tile badge 2 + send pill count 2

    await tester.enterText(find.byType(TextField), 'Two photos');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(sentBatch.length, 2);
    expect(sentBatch[0].fileName, 'photo_g1.jpg');
    expect(sentBatch[0].caption, '');
    expect(sentBatch[1].fileName, 'photo_g3.jpg');
    expect(sentBatch[1].caption, 'Two photos');
  });

  testWidgets(
      'ConversationScreen places DP next to back button with bold name and Deaf/Hearing state',
      (tester) async {
    final auth = AuthController(_FakeAuthRepository());
    final repo = _FakeConversationRepository();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ConversationScreen(
          chat: ChatPreview(
            chatId: 'c_header',
            peerId: 'p_header',
            peerName: 'ashir 2',
            peerUsername: 'ashir2',
            lastMessage: 'Salam',
            updatedAt: DateTime(2026, 12, 16, 21, 50),
            peerRole: 'deaf',
          ),
          auth: auth,
          repo: repo,
          onStartVideoCall: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final backRect = tester.getRect(find.byType(GlassButton));
    final avatarRect = tester.getRect(find.byType(AppAvatar));
    final nameFinder = find.text('ashir 2');
    final nameRect = tester.getRect(nameFinder);
    final roleFinder = find.text('Deaf');
    final roleRect = tester.getRect(roleFinder);

    expect(avatarRect.left, greaterThan(backRect.right));
    expect(nameRect.left, greaterThan(avatarRect.right));
    expect(roleRect.top, greaterThanOrEqualTo(nameRect.bottom));

    final nameWidget = tester.widget<Text>(nameFinder);
    final roleWidget = tester.widget<Text>(roleFinder);
    expect(nameWidget.style?.fontWeight, FontWeight.w700);
    expect(roleWidget.style?.color, LafzioColors.light.tileEar);
    expect(roleWidget.style?.color, isNot(nameWidget.style?.color));
  });

  testWidgets(
      'ConversationScreen auto-shrinks long peer name on 1 line, wraps very long names to 2 lines, and MessageBubble wraps full document filename',
      (tester) async {
    final auth = AuthController(_FakeAuthRepository());
    final repo = _FakeConversationRepository();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Center(
          child: SizedBox(
            width: 400,
            child: ConversationScreen(
              chat: ChatPreview(
                chatId: 'c_long1',
                peerId: 'p_long1',
                peerName: 'Muhammad Ashir',
                peerUsername: 'ashir',
                lastMessage: 'Hi',
                updatedAt: DateTime(2026, 12, 16, 22, 0),
                peerRole: 'hearing',
              ),
              auth: auth,
              repo: repo,
              onStartVideoCall: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final shrunkName = tester.widget<Text>(find.text('Muhammad Ashir'));
    expect(shrunkName.maxLines, 1);
    expect(shrunkName.style?.fontSize, lessThan(17.0));
    expect(tester.widget<Text>(find.text('Hearing')).style?.color,
        LafzioColors.light.accent);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Center(
          child: SizedBox(
            width: 360,
            child: ConversationScreen(
              chat: ChatPreview(
                chatId: 'c_long2',
                peerId: 'p_long2',
                peerName: 'Syed Muhammad Abdul Rehman Qureshi',
                peerUsername: 'abdulrehman',
                lastMessage: 'Hi',
                updatedAt: DateTime(2026, 12, 16, 22, 0),
                peerRole: 'deaf',
              ),
              auth: auth,
              repo: repo,
              onStartVideoCall: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final wrappedName =
        tester.widget<Text>(find.text('Syed Muhammad Abdul Rehman Qureshi'));
    expect(wrappedName.maxLines, 2);
    expect(wrappedName.style?.fontSize, 13.0);

    const longDoc = 'Week 8 and 9 Feature Engineering Presentation.pdf';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: MessageBubble(
            text: '',
            isMine: true,
            timeLabel: '10:09 pm',
            mediaType: MessageMediaType.document,
            mediaUrl: 'https://example.com/doc.pdf',
            mediaName: longDoc,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final docWidget = tester.widget<Text>(find.text(longDoc));
    expect(docWidget.maxLines, isNull);
    expect(docWidget.softWrap, isTrue);
  });
}

class _FakeConversationRepository extends ConversationRepository {
  _FakeConversationRepository() : super(LocalDbService.instance);

  @override
  Future<List<ChatMessage>> loadCachedMessages(String chatId) async => [];

  @override
  Future<List<ChatMessage>> syncRemoteMessages(String chatId) async => [];

  @override
  Future<void> markIncomingRead({
    required String chatId,
    required String myUserId,
  }) async {}

  @override
  Future<String?> fetchPeerRole(String peerId) async => null;
}

class _FakeCallDb extends LocalDbService {
  _FakeCallDb({required this.calls, required this.avatarsByPeer})
      : super.forTest();
  final List<CallRecord> calls;
  final Map<String, String> avatarsByPeer;

  @override
  Future<List<CallRecord>> getCalls() async => calls;

  @override
  Future<String?> getPeerAvatarUrl(String peerId) async =>
      avatarsByPeer[peerId];
}

class _FakeAuthRepository extends AuthRepository {
  @override
  Future<UserProfile> login({
    required String phone,
    required String password,
  }) async {
    return UserProfile(
      id: 'u_test',
      name: 'Ashir',
      username: 'ashir',
      phone: phone,
      role: UserRole.hearing,
    );
  }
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
