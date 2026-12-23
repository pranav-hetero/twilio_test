import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twilio_video/twilio_video.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const methodChannel = MethodChannel('twilio_video/methods');
  const eventChannelName = 'twilio_video/events';

  final calls = <MethodCall>[];
  bool isFrontCamera = true;

  Future<void> emitNativeEvent(Map<String, dynamic> payload) async {
    final encoded = const StandardMethodCodec().encodeSuccessEnvelope(payload);
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(eventChannelName, encoded, (_) {});
  }

  setUp(() {
    calls.clear();
    isFrontCamera = true;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'requestPermissions':
              return true;
            case 'connect':
              final args = Map<String, dynamic>.from(call.arguments as Map);
              final token = args['token'] as String?;
              final roomName = args['roomName'] as String?;
              if (token == null || roomName == null) {
                throw PlatformException(
                  code: 'INVALID_ARGUMENTS',
                  message: 'token and roomName are required',
                );
              }
              return {
                'sid': 'RM_IOS_001',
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
            case 'disconnect':
            case 'setAudioEnabled':
            case 'setVideoEnabled':
            case 'dispose':
              return null;
            case 'switchCamera':
              isFrontCamera = !isFrontCamera;
              await emitNativeEvent({
                'event': 'cameraSwitched',
                'data': {'isFrontCamera': isFrontCamera},
              });
              return true;
            case 'publishData':
              return true;
            default:
              throw PlatformException(code: 'UNIMPLEMENTED');
          }
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          const EventChannel(eventChannelName),
          MockStreamHandler.inline(onListen: (_, _) {}, onCancel: (_) {}),
        );
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(const EventChannel(eventChannelName), null);
  });

  group('twilio_video iOS MethodChannel contract', () {
    test('requestPermissions returns boolean from iOS channel', () async {
      final granted = await TwilioVideo.requestPermissions();
      expect(granted, isTrue);
      expect(calls.single.method, 'requestPermissions');
    });

    test('connect sends options and parses initial iOS connecting payload', () async {
      const options = TwilioConnectOptions(
        enableAudio: true,
        enableVideo: false,
        enableDataTracks: true,
        enableDominantSpeaker: true,
        enableNetworkQuality: false,
        audioCodecs: 'opus',
        videoCodecs: 'VP8',
      );

      final room = await TwilioVideo.connect(
        token: 'eyJ.mock.jwt',
        roomName: 'ios-sim-room',
        options: options,
      );

      expect(room.sid, 'RM_IOS_001');
      expect(room.name, 'ios-sim-room');
      expect(room.state, TwilioRoomState.connecting);
      expect(room.localParticipant.isLocal, isTrue);

      final args = Map<String, dynamic>.from(calls.single.arguments as Map);
      expect(args['token'], 'eyJ.mock.jwt');
      expect(args['roomName'], 'ios-sim-room');
      final sentOpts = Map<String, dynamic>.from(args['options'] as Map);
      expect(sentOpts['enableVideo'], isFalse);
      expect(sentOpts['enableNetworkQuality'], isFalse);
      expect(sentOpts['audioCodecs'], 'opus');
      expect(sentOpts['videoCodecs'], 'VP8');
    });

    test('audio, video, camera switch, publishData, disconnect, dispose', () async {
      await TwilioVideo.setAudioEnabled(false);
      await TwilioVideo.setVideoEnabled(false);

      final eventsFuture = TwilioVideo.events.first;
      final switched = await TwilioVideo.switchCamera();
      expect(switched, isTrue);
      final switchedEvent = await eventsFuture;
      expect(switchedEvent, isA<CameraSwitchedEvent>());
      expect((switchedEvent as CameraSwitchedEvent).isFrontCamera, isFalse);

      await TwilioVideo.publishData('ping-ios');
      await TwilioVideo.disconnect();
      await TwilioVideo.dispose();

      expect(
        calls.map((c) => c.method).toList(),
        [
          'setAudioEnabled',
          'setVideoEnabled',
          'switchCamera',
          'publishData',
          'disconnect',
          'dispose',
        ],
      );
      expect(calls[0].arguments, {'enabled': false});
      expect(calls[1].arguments, {'enabled': false});
      expect(calls[3].arguments, {'message': 'ping-ios'});
    });

    test('publishData throws PUBLISH_DATA_FAILED when native returns false', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (call) async {
            if (call.method == 'publishData') return false;
            return null;
          });

      await expectLater(
        TwilioVideo.publishData('no-track'),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'PUBLISH_DATA_FAILED',
          ),
        ),
      );
    });
  });

  group('twilio_video iOS EventChannel parsing', () {
    test('parses all iOS RoomManager events cleanly', () async {
      final received = <TwilioEvent>[];
      final sub = TwilioVideo.events.listen(received.add);

      final samplePayloads = <Map<String, dynamic>>[
        {'event': 'roomConnecting', 'data': {'roomName': 'room-1'}},
        {
          'event': 'roomConnected',
          'data': {
            'sid': 'RM1',
            'name': 'room-1',
            'state': 'connected',
            'dominantSpeakerSid': 'PA_REMOTE',
            'localParticipant': {
              'sid': 'PA_LOCAL',
              'identity': 'ios-user',
              'isLocal': true,
              'networkQualityLevel': 4,
              'audioTracks': [
                {
                  'sid': 'MT_A1',
                  'name': 'microphone',
                  'trackType': 'audio',
                  'isSubscribed': true,
                  'isEnabled': true,
                },
              ],
              'videoTracks': [
                {
                  'sid': 'MT_V1',
                  'name': 'camera',
                  'trackType': 'video',
                  'isSubscribed': true,
                  'isEnabled': true,
                },
              ],
              'dataTracks': <dynamic>[],
            },
            'remoteParticipants': [
              {
                'sid': 'PA_REMOTE',
                'identity': 'peer-1',
                'isLocal': false,
                'networkQualityLevel': 5,
                'audioTracks': <dynamic>[],
                'videoTracks': <dynamic>[],
                'dataTracks': <dynamic>[],
              },
            ],
          },
        },
        {
          'event': 'roomConnectFailed',
          'data': {'code': 20101, 'message': 'Invalid Access Token'},
        },
        {
          'event': 'roomReconnecting',
          'data': {'roomSid': 'RM1', 'code': 53405, 'message': 'Reconnecting'},
        },
        {
          'event': 'roomReconnected',
          'data': {
            'sid': 'RM1',
            'name': 'room-1',
            'state': 'connected',
            'localParticipant': {'sid': 'PA_LOCAL', 'identity': 'ios-user'},
            'remoteParticipants': <dynamic>[],
          },
        },
        {
          'event': 'roomDisconnected',
          'data': {'roomSid': 'RM1', 'code': null, 'message': null},
        },
        {
          'event': 'participantConnected',
          'data': {
            'sid': 'PA_2',
            'identity': 'bob',
            'isLocal': false,
            'networkQualityLevel': 3,
          },
        },
        {
          'event': 'participantDisconnected',
          'data': {'participantSid': 'PA_2', 'identity': 'bob'},
        },
        {
          'event': 'participantReconnecting',
          'data': {'participantSid': 'PA_2'},
        },
        {
          'event': 'participantReconnected',
          'data': {'participantSid': 'PA_2'},
        },
        {
          'event': 'trackPublished',
          'data': {
            'participantSid': 'PA_2',
            'sid': 'MT_RV1',
            'name': 'camera',
            'trackType': 'video',
            'isSubscribed': false,
            'isEnabled': true,
          },
        },
        {
          'event': 'trackUnpublished',
          'data': {
            'participantSid': 'PA_2',
            'trackSid': 'MT_RV1',
            'trackType': 'video',
          },
        },
        {
          'event': 'trackSubscribed',
          'data': {
            'participantSid': 'PA_2',
            'sid': 'MT_RV1',
            'name': 'camera',
            'trackType': 'video',
            'isSubscribed': true,
            'isEnabled': true,
          },
        },
        {
          'event': 'trackUnsubscribed',
          'data': {
            'participantSid': 'PA_2',
            'trackSid': 'MT_RV1',
            'trackType': 'video',
          },
        },
        {
          'event': 'trackSubscriptionFailed',
          'data': {
            'participantSid': 'PA_2',
            'trackSid': 'MT_RV1',
            'code': 53600,
            'message': 'Subscription failed',
          },
        },
        {
          'event': 'trackPublicationFailed',
          'data': {
            'participantSid': 'PA_LOCAL',
            'trackName': 'camera',
            'trackType': 'video',
            'code': 53400,
            'message': 'Publication failed',
          },
        },
        {
          'event': 'trackEnabled',
          'data': {'participantSid': 'PA_2', 'trackSid': 'MT_RV1'},
        },
        {
          'event': 'trackDisabled',
          'data': {'participantSid': 'PA_2', 'trackSid': 'MT_RV1'},
        },
        {
          'event': 'dataTrackMessage',
          'data': {
            'participantSid': '',
            'trackSid': 'data',
            'message': 'hello',
          },
        },
        {
          'event': 'dominantSpeakerChanged',
          'data': {'participantSid': 'PA_2'},
        },
        {
          'event': 'networkQualityChanged',
          'data': {'participantSid': 'PA_LOCAL', 'level': 5},
        },
        {
          'event': 'cameraSwitched',
          'data': {'isFrontCamera': false},
        },
        {
          'event': 'error',
          'data': {'code': 53000, 'message': 'Signaling error', 'platformCode': '53000'},
        },
        {'event': 'futureEvent', 'data': {'foo': 'bar'}},
      ];

      for (final p in samplePayloads) {
        await emitNativeEvent(p);
      }
      await pumpEventQueue();
      await sub.cancel();

      expect(received.length, samplePayloads.length);
      expect(received[0], isA<RoomConnectingEvent>());
      expect(received[1], isA<RoomConnectedEvent>());
      expect((received[1] as RoomConnectedEvent).roomInfo.dominantSpeakerSid, 'PA_REMOTE');
      expect(received[2], isA<RoomConnectFailedEvent>());
      expect(received[3], isA<RoomReconnectingEvent>());
      expect(received[4], isA<RoomReconnectedEvent>());
      expect(received[5], isA<RoomDisconnectedEvent>());
      expect(received[6], isA<ParticipantConnectedEvent>());
      expect(received[7], isA<ParticipantDisconnectedEvent>());
      expect(received[8], isA<ParticipantReconnectingEvent>());
      expect(received[9], isA<ParticipantReconnectedEvent>());
      expect(received[10], isA<TrackPublishedEvent>());
      expect(received[11], isA<TrackUnpublishedEvent>());
      expect(received[12], isA<TrackSubscribedEvent>());
      expect(received[13], isA<TrackUnsubscribedEvent>());
      expect(received[14], isA<TrackSubscriptionFailedEvent>());
      expect(received[15], isA<TrackPublicationFailedEvent>());
      expect(received[16], isA<TrackEnabledEvent>());
      expect(received[17], isA<TrackDisabledEvent>());
      expect(received[18], isA<DataTrackMessageEvent>());
      expect(received[19], isA<DominantSpeakerChangedEvent>());
      expect((received[20] as NetworkQualityChangedEvent).level, NetworkQualityLevel.five);
      expect((received[21] as CameraSwitchedEvent).isFrontCamera, isFalse);
      expect(received[22], isA<TwilioErrorEvent>());
      expect(received[23], isA<UnknownTwilioEvent>());
    });
  });

  group('TwilioVideoView iOS UiKitView', () {
    testWidgets('renders UiKitView with expected viewType and creationParams on iOS', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TwilioVideoView(
              trackSid: 'MT_V1',
              isLocal: true,
              mirror: true,
              scaleType: 'fit',
            ),
          ),
        ),
      );

      final uiKitFinder = find.byType(UiKitView);
      expect(uiKitFinder, findsOneWidget);
      final uiKitView = tester.widget<UiKitView>(uiKitFinder);
      expect(uiKitView.viewType, 'twilio_video/video_view');
      expect(uiKitView.creationParams, {
        'trackSid': 'MT_V1',
        'isLocal': true,
        'mirror': true,
        'scaleType': 'fit',
      });
      expect(uiKitView.creationParamsCodec, isA<StandardMessageCodec>());

      debugDefaultTargetPlatformOverride = null;
    });
  });
}
