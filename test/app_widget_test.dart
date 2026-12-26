import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twilio_test/main.dart';
import 'package:twilio_test/models/event_log_entry.dart';
import 'package:twilio_test/screens/event_log_screen.dart';
import 'package:twilio_test/services/twilio_video_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const videoChannel = MethodChannel('twilio_video/methods');
  const videoEventName = 'twilio_video/events';
  const chatChannel = MethodChannel('twilio_conversations');
  const chatEventName = 'twilio_conversations/events';

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(videoChannel, (call) async {
          switch (call.method) {
            case 'requestPermissions':
              return true;
            case 'connect':
              return {
                'sid': 'RM_WIDGET',
                'name': 'ios-test-room',
                'state': 'connecting',
                'localParticipant': {
                  'sid': '',
                  'identity': '',
                  'isLocal': true,
                  'audioTracks': <dynamic>[],
                  'videoTracks': <dynamic>[],
                  'dataTracks': <dynamic>[],
                },
                'remoteParticipants': <dynamic>[],
              };
            case 'switchCamera':
              return true;
            case 'publishData':
              return true;
            default:
              return null;
          }
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(chatChannel, (call) async {
          switch (call.method) {
            case 'getPlatformVersion':
              return 'iOS 18.2';
            case 'createConversation':
              return {
                'sid': 'CH_WIDGET',
                'friendlyName': 'iOS Test Chat',
                'status': 'joined',
              };
            case 'sendMessage':
              return {
                'sid': 'IM_WIDGET',
                'conversationSid': 'CH_WIDGET',
                'author': 'tester',
                'body': 'hello chat',
                'messageIndex': 0,
              };
            case 'getMessages':
              return [
                {
                  'sid': 'IM_WIDGET',
                  'conversationSid': 'CH_WIDGET',
                  'author': 'tester',
                  'body': 'hello chat',
                  'messageIndex': 0,
                },
              ];
            default:
              return null;
          }
        });

    for (final name in [videoEventName, chatEventName]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
            EventChannel(name),
            MockStreamHandler.inline(onListen: (_, _) {}, onCancel: (_) {}),
          );
    }
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(videoChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(chatChannel, null);
    for (final name in [videoEventName, chatEventName]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(EventChannel(name), null);
    }
  });

  testWidgets('Video, Conversations, and Events tabs exercise plugin flows', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tester.pumpWidget(const TwilioTestApp(autoLoadEnvAsset: false));
      await tester.pumpAndSettle();

      Future<void> tapVisible(Key key) async {
        final finder = find.byKey(key);
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            finder,
            150,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      // Enter Twilio API keys in the Keys tab and mint tokens inside the app
      await tester.tap(find.byKey(const Key('nav_creds_tab')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('creds_account_sid_input')),
        'AC_dummy_account_sid',
      );
      await tester.enterText(
        find.byKey(const Key('creds_api_key_sid_input')),
        'SK_dummy_api_key_sid',
      );
      await tester.enterText(
        find.byKey(const Key('creds_api_secret_input')),
        'dummy_api_secret_value',
      );
      await tester.enterText(
        find.byKey(const Key('creds_service_sid_input')),
        'IS_dummy_service_sid',
      );
      await tapVisible(const Key('creds_gen_video_btn'));
      expect(find.byKey(const Key('creds_video_jwt_text')), findsOneWidget);

      await tapVisible(const Key('creds_gen_chat_btn'));
      expect(find.byKey(const Key('creds_chat_jwt_text')), findsOneWidget);

      // Switch back to Video tab and auto-generate + connect
      await tester.tap(find.byKey(const Key('nav_video_tab')));
      await tester.pumpAndSettle();

      // Video tab: permissions + connect + preview UiKitView
      await tapVisible(const Key('video_permissions_btn'));
      expect(find.text('Camera & microphone granted'), findsOneWidget);

      await tapVisible(const Key('video_generate_token_btn'));
      await tapVisible(const Key('video_connect_btn'));
      expect(find.textContaining('Connecting to ios-test-room'), findsOneWidget);

      await tapVisible(const Key('video_toggle_audio_btn'));
      expect(find.text('Audio muted'), findsOneWidget);

      await tapVisible(const Key('video_publish_data_btn'));
      expect(find.text('Published data: hello-from-flutter'), findsOneWidget);

      await tapVisible(const Key('video_force_preview_switch'));
      expect(find.byType(UiKitView), findsOneWidget);
      var uiKit = tester.widget<UiKitView>(find.byType(UiKitView));
      expect((uiKit.creationParams as Map)['scaleType'], 'fill');

      await tester.ensureVisible(find.text('Fit'));
      await tester.tap(find.text('Fit'));
      await tester.pumpAndSettle();
      uiKit = tester.widget<UiKitView>(find.byType(UiKitView));
      expect((uiKit.creationParams as Map)['scaleType'], 'fit');

      // Switch to Conversations tab
      await tester.tap(find.byKey(const Key('nav_chat_tab')));
      await tester.pumpAndSettle();

      await tapVisible(const Key('chat_platform_version_btn'));
      expect(
        tester.widget<Text>(find.byKey(const Key('chat_status_text'))).data,
        'Platform: iOS 18.2',
      );

      await tapVisible(const Key('chat_generate_token_btn'));
      await tapVisible(const Key('chat_initialize_btn'));
      expect(find.text('Client initialized'), findsOneWidget);

      await tapVisible(const Key('chat_create_conv_btn'));
      expect(find.text('Created CH_WIDGET'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('chat_lookup_sid_input')));
      await tester.enterText(
        find.byKey(const Key('chat_lookup_sid_input')),
        'CH_WIDGET',
      );
      await tapVisible(const Key('chat_join_conv_btn'));
      expect(find.text('Joined CH_WIDGET'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('chat_message_input')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.byKey(const Key('chat_message_input')),
        'hello chat',
      );
      await tapVisible(const Key('chat_send_message_btn'));
      expect(find.text('Sent message #0'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('chat_message_count_input')),
        '25',
      );
      await tapVisible(const Key('chat_get_messages_btn'));
      expect(find.text('Loaded 1 message(s)'), findsOneWidget);

      // Switch to Events tab and verify logs captured + filtering + clear works
      await tester.tap(find.byKey(const Key('nav_events_tab')));
      await tester.pumpAndSettle();
      expect(find.textContaining('getMessages'), findsWidgets);

      await tester.tap(find.descendant(
        of: find.byType(SegmentedButton<LogFilter>),
        matching: find.text('Video'),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('requestPermissions'), findsWidgets);

      await tester.tap(find.byKey(const Key('clear_logs_btn')));
      await tester.pumpAndSettle();
      expect(find.text('No events recorded yet'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('TwilioVideoController auto-requests permissions before connect', () async {
    final invoked = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(videoChannel, (call) async {
          invoked.add(call.method);
          if (call.method == 'requestPermissions') return true;
          if (call.method == 'connect') {
            return {
              'sid': 'RM_AUTO',
              'name': 'auto-room',
              'state': 'connecting',
              'localParticipant': {
                'sid': '',
                'identity': '',
                'isLocal': true,
                'audioTracks': <dynamic>[],
                'videoTracks': <dynamic>[],
                'dataTracks': <dynamic>[],
              },
              'remoteParticipants': <dynamic>[],
            };
          }
          return null;
        });

    final logs = <EventLogEntry>[];
    final controller = TwilioVideoController(onLog: logs.add);
    addTearDown(controller.dispose);

    final room = await controller.connect(
      token: 'jwt-token',
      roomName: 'auto-room',
    );
    expect(room, isNotNull);
    expect(invoked, ['requestPermissions', 'connect']);
  });
}
