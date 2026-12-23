import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:twilio_conversations_chat/twilio_conversations_chat.dart';
import 'package:twilio_test/services/twilio_token_generator.dart';
import 'package:twilio_video/twilio_video.dart';

const _envAccountSid = String.fromEnvironment('TWILIO_ACCOUNT_SID');
const _envApiKeySid = String.fromEnvironment('TWILIO_API_KEY_SID');
const _envApiSecret = String.fromEnvironment('TWILIO_API_SECRET');
const _envServiceSid = String.fromEnvironment(
  'TWILIO_CONVERSATIONS_SERVICE_SID',
);
const _envIdentity = String.fromEnvironment(
  'TWILIO_IDENTITY',
  defaultValue: 'ios-integration-tester',
);

const _rawVideoToken = String.fromEnvironment('TWILIO_VIDEO_TOKEN');
const _roomName = String.fromEnvironment(
  'TWILIO_ROOM_NAME',
  defaultValue: 'ios-integration-room',
);
const _rawChatToken = String.fromEnvironment('TWILIO_CHAT_TOKEN');

String _resolveVideoToken() {
  if (_rawVideoToken.isNotEmpty) return _rawVideoToken;
  if (_envAccountSid.isNotEmpty &&
      _envApiKeySid.isNotEmpty &&
      _envApiSecret.isNotEmpty) {
    return TwilioTokenGenerator.generateVideoToken(
      accountSid: _envAccountSid,
      apiKeySid: _envApiKeySid,
      apiKeySecret: _envApiSecret,
      identity: _envIdentity,
      roomName: _roomName,
    );
  }
  return '';
}

String _resolveChatToken() {
  if (_rawChatToken.isNotEmpty) return _rawChatToken;
  if (_envAccountSid.isNotEmpty &&
      _envApiKeySid.isNotEmpty &&
      _envApiSecret.isNotEmpty &&
      _envServiceSid.isNotEmpty) {
    return TwilioTokenGenerator.generateChatToken(
      accountSid: _envAccountSid,
      apiKeySid: _envApiKeySid,
      apiKeySecret: _envApiSecret,
      identity: _envIdentity,
      chatServiceSid: _envServiceSid,
    );
  }
  return '';
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final videoToken = _resolveVideoToken();
  final chatToken = _resolveChatToken();

  group('twilio_conversations_chat iOS integration', () {
    final chat = TwilioConversations.instance;

    testWidgets('getPlatformVersion returns iOS version string', (
      tester,
    ) async {
      final version = await chat.getPlatformVersion();
      expect(version, isNotNull);
      expect(version, isNotEmpty);
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        expect(version, startsWith('iOS '));
      }
    });

    testWidgets('native Swift validation & client_not_ready errors', (
      tester,
    ) async {
      await expectLater(
        chat.initialize('   '),
        throwsA(
          isA<TwilioConversationException>().having(
            (e) => e.code,
            'code',
            TwilioErrorCodes.authenticationError,
          ),
        ),
      );

      await expectLater(
        chat.getMyConversations(),
        throwsA(
          isA<TwilioConversationException>().having(
            (e) => e.code,
            'code',
            TwilioErrorCodes.clientNotReady,
          ),
        ),
      );

      await expectLater(
        chat.getConversation(''),
        throwsA(
          isA<TwilioConversationException>().having(
            (e) => e.code,
            'code',
            'invalid_argument',
          ),
        ),
      );

      await chat.shutdown();
    });

    testWidgets(
      'live E2E conversation lifecycle (uses TWILIO_CHAT_TOKEN or API keys)',
      (tester) async {
        final readyFuture = chat.events.firstWhere(
          (e) => e is ClientReadyEvent,
        );
        await chat.initialize(chatToken);
        await readyFuture.timeout(const Duration(seconds: 15));

        final conv = await chat.createConversation(
          friendlyName: 'iOS Integration Room',
        );
        expect(conv.sid, startsWith('CH'));

        final msg = await chat.sendMessage(conv.sid, 'Hello from iOS test');
        expect(msg.body, 'Hello from iOS test');

        final messages = await chat.getMessages(conv.sid, count: 10);
        expect(messages.any((m) => m.sid == msg.sid), isTrue);

        await chat.leaveConversation(conv.sid);
        await chat.shutdown();
      },
      skip: chatToken.isEmpty,
    );
  });

  group('twilio_video iOS integration', () {
    testWidgets('requestPermissions and safe idle media controls', (
      tester,
    ) async {
      final granted = await TwilioVideo.requestPermissions();
      expect(granted, isA<bool>());

      await TwilioVideo.setAudioEnabled(true);
      await TwilioVideo.setVideoEnabled(false);
      final switched = await TwilioVideo.switchCamera();
      expect(switched, isA<bool>());

      await expectLater(
        TwilioVideo.publishData('idle-test'),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'PUBLISH_DATA_FAILED',
          ),
        ),
      );
      await TwilioVideo.disconnect();
      await TwilioVideo.dispose();
    });

    testWidgets('TwilioVideoView mounts native iOS PlatformView without crash', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 240,
              height: 180,
              child: TwilioVideoView(isLocal: true, mirror: true),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(TwilioVideoView), findsOneWidget);
    });

    testWidgets(
      'live E2E video room connect (uses TWILIO_VIDEO_TOKEN or API keys)',
      (tester) async {
        final connectedFuture = TwilioVideo.events.firstWhere(
          (e) => e is RoomConnectedEvent || e is RoomConnectFailedEvent,
        );

        final initial = await TwilioVideo.connect(
          token: videoToken,
          roomName: _roomName,
          options: const TwilioConnectOptions(
            enableAudio: true,
            enableVideo: false,
            enableDataTracks: true,
          ),
        );
        expect(initial.name, _roomName);

        final event = await connectedFuture.timeout(const Duration(seconds: 15));
        expect(event, isA<RoomConnectedEvent>());

        await TwilioVideo.publishData('ios-e2e-ping');
        await TwilioVideo.disconnect();
        await TwilioVideo.dispose();
      },
      skip: videoToken.isEmpty,
    );
  });
}
