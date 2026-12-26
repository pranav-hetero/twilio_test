import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twilio_test/main.dart';
import 'package:twilio_test/models/event_log_entry.dart';
import 'package:twilio_test/services/plugin_self_test_runner.dart';
import 'package:twilio_test/services/twilio_credentials_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const videoChannel = MethodChannel('twilio_video/methods');
  const videoEventName = 'twilio_video/events';
  const chatChannel = MethodChannel('twilio_conversations');
  const chatEventName = 'twilio_conversations/events';

  Future<void> emitEvent(String channelName, Map<String, dynamic> payload) async {
    final encoded = const StandardMethodCodec().encodeSuccessEnvelope(payload);
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(channelName, encoded, (_) {});
  }

  void setupMockChannels({required bool connected}) {
    var chatInitialized = false;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(videoChannel, (call) async {
          switch (call.method) {
            case 'requestPermissions':
              return true;
            case 'setAudioEnabled':
            case 'setVideoEnabled':
            case 'disconnect':
              return null;
            case 'switchCamera':
              return true;
            case 'publishData':
              if (!connected) {
                throw PlatformException(
                  code: 'PUBLISH_DATA_FAILED',
                  message: 'Not connected',
                );
              }
              return true;
            case 'connect':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              final roomName = args['roomName'] as String;
              Future<void>.microtask(() async {
                await emitEvent(videoEventName, {
                  'event': 'roomConnected',
                  'data': {
                    'sid': 'RM_SELFTEST',
                    'name': roomName,
                    'state': 'connected',
                    'localParticipant': {
                      'sid': 'PA_LOCAL',
                      'identity': 'tester',
                      'isLocal': true,
                      'audioTracks': <dynamic>[],
                      'videoTracks': <dynamic>[],
                      'dataTracks': <dynamic>[],
                    },
                    'remoteParticipants': <dynamic>[],
                  },
                });
              });
              return {
                'sid': 'RM_SELFTEST',
                'name': roomName,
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
            default:
              return null;
          }
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(chatChannel, (call) async {
          final args =
              call.arguments is Map
                  ? Map<String, dynamic>.from(call.arguments as Map)
                  : <String, dynamic>{};
          switch (call.method) {
            case 'getPlatformVersion':
              return 'iOS 18.2';
            case 'shutdown':
              chatInitialized = false;
              return null;
            case 'initialize':
              final token = (args['token'] as String?) ?? '';
              if (token.trim().isEmpty) {
                throw PlatformException(
                  code: 'authentication_error',
                  message: 'Blank token',
                );
              }
              chatInitialized = true;
              Future<void>.microtask(() async {
                await emitEvent(chatEventName, {
                  'eventType': 'clientReady',
                  'data': {'status': 'completed'},
                });
              });
              return null;
            case 'getMyConversations':
              if (!chatInitialized) {
                throw PlatformException(
                  code: 'client_not_ready',
                  message: 'Client not ready',
                );
              }
              return <dynamic>[];
            case 'getConversation':
              final sid = (args['sidOrUniqueName'] as String?) ?? '';
              if (sid.isEmpty) {
                throw PlatformException(
                  code: 'invalid_argument',
                  message: 'Empty SID',
                );
              }
              return {'sid': sid, 'status': 'joined'};
            case 'createConversation':
              return {
                'sid': 'CH_SELFTEST',
                'friendlyName': args['friendlyName'],
                'status': 'joined',
              };
            case 'sendMessage':
              return {
                'sid': 'IM_SELFTEST',
                'conversationSid': args['conversationSid'],
                'author': 'tester',
                'body': args['body'],
                'messageIndex': 0,
              };
            case 'getMessages':
              return [
                {
                  'sid': 'IM_SELFTEST',
                  'conversationSid': args['conversationSid'],
                  'author': 'tester',
                  'body': 'In-app self-test ping',
                  'messageIndex': 0,
                },
              ];
            case 'leaveConversation':
              return null;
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
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(videoChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(chatChannel, null);
    for (final name in [videoEventName, chatEventName]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(EventChannel(name), null);
    }
  });

  test('PluginSelfTestRunner passes offline checks and skips live E2E without keys', () async {
    setupMockChannels(connected: false);
    final logs = <EventLogEntry>[];
    final creds = TwilioCredentialsController(
      accountSid: '',
      apiKeySid: '',
      apiKeySecret: '',
      chatServiceSid: '',
    );
    final runner = PluginSelfTestRunner(
      credentialsController: creds,
      onLog: logs.add,
    );
    addTearDown(() {
      runner.dispose();
      creds.dispose();
    });

    await runner.runAll();

    expect(runner.passedCount, 5);
    expect(runner.failedCount, 0);
    expect(runner.skippedCount, 2);
    expect(logs.length, 7);
  });

  test('PluginSelfTestRunner runs live E2E checks when credentials are configured', () async {
    setupMockChannels(connected: false);

    // Override publishData to fail when idle and succeed after connect()
    var roomConnected = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(videoChannel, (call) async {
          switch (call.method) {
            case 'requestPermissions':
              return true;
            case 'switchCamera':
              return true;
            case 'setAudioEnabled':
            case 'setVideoEnabled':
              return null;
            case 'disconnect':
              roomConnected = false;
              return null;
            case 'publishData':
              if (!roomConnected) {
                throw PlatformException(
                  code: 'PUBLISH_DATA_FAILED',
                  message: 'Not connected',
                );
              }
              return true;
            case 'connect':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              final roomName = args['roomName'] as String;
              roomConnected = true;
              Future<void>.microtask(() async {
                await emitEvent(videoEventName, {
                  'event': 'roomConnected',
                  'data': {
                    'sid': 'RM_SELFTEST',
                    'name': roomName,
                    'state': 'connected',
                    'localParticipant': {
                      'sid': 'PA_LOCAL',
                      'identity': 'tester',
                      'isLocal': true,
                      'audioTracks': <dynamic>[],
                      'videoTracks': <dynamic>[],
                      'dataTracks': <dynamic>[],
                    },
                    'remoteParticipants': <dynamic>[],
                  },
                });
              });
              return {
                'sid': 'RM_SELFTEST',
                'name': roomName,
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
            default:
              return null;
          }
        });

    final logs = <EventLogEntry>[];
    final creds = TwilioCredentialsController(
      accountSid: 'AC_dummy_account_sid',
      apiKeySid: 'SK_dummy_api_key_sid',
      apiKeySecret: 'secret-value-for-testing',
      chatServiceSid: 'IS_dummy_service_sid',
      identity: 'tester',
      defaultRoomName: 'test-room',
    );
    final runner = PluginSelfTestRunner(
      credentialsController: creds,
      onLog: logs.add,
    );
    addTearDown(() {
      runner.dispose();
      creds.dispose();
    });

    await runner.runAll();

    expect(runner.passedCount, 7);
    expect(runner.failedCount, 0);
    expect(runner.skippedCount, 0);
  });

  testWidgets('Tests tab displays runner UI and updates summary badges on run', (
    tester,
  ) async {
    setupMockChannels(connected: false);
    await tester.pumpWidget(const TwilioTestApp(autoLoadEnvAsset: false));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_tests_tab')));
    await tester.pumpAndSettle();

    expect(find.text('In-App Plugin Verification'), findsOneWidget);
    expect(find.text('PENDING'), findsWidgets);

    await tester.tap(find.byKey(const Key('self_test_run_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Pass 5'), findsOneWidget);
    expect(find.text('Fail 0'), findsOneWidget);
    expect(find.text('Skip 2'), findsOneWidget);
    expect(find.textContaining('PASSED'), findsWidgets);

    await tester.scrollUntilVisible(
      find.byKey(const Key('self_test_card_video_live_e2e')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('SKIPPED'), findsWidgets);

    await tester.tap(find.byKey(const Key('self_test_clear_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Pass 0'), findsOneWidget);
    expect(find.text('PENDING'), findsWidgets);
  });
}
