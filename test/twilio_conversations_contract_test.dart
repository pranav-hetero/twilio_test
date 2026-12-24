import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twilio_conversations_chat/twilio_conversations_chat.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const methodChannel = MethodChannel('twilio_conversations');
  const eventChannelName = 'twilio_conversations/events';

  final calls = <MethodCall>[];
  bool initialized = false;

  Future<void> emitNativeEvent(Map<String, dynamic> payload) async {
    final encoded = const StandardMethodCodec().encodeSuccessEnvelope(payload);
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(eventChannelName, encoded, (_) {});
  }

  setUp(() {
    calls.clear();
    initialized = false;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, (call) async {
          calls.add(call);
          final args =
              call.arguments is Map
                  ? Map<String, dynamic>.from(call.arguments as Map)
                  : <String, dynamic>{};

          switch (call.method) {
            case 'getPlatformVersion':
              return 'iOS 18.2';
            case 'initialize':
              final token = args['token'] as String?;
              if (token == null || token.trim().isEmpty) {
                throw PlatformException(
                  code: 'authentication_error',
                  message: 'Token cannot be null or empty',
                );
              }
              initialized = true;
              return null;
            case 'updateToken':
              if (!initialized) {
                throw PlatformException(
                  code: 'client_not_ready',
                  message: 'Client is not initialized',
                );
              }
              final token = args['token'] as String?;
              if (token == null || token.trim().isEmpty) {
                throw PlatformException(
                  code: 'authentication_error',
                  message: 'Token cannot be null or empty',
                );
              }
              return null;
            case 'shutdown':
              initialized = false;
              return null;
            case 'getConversation':
              if (!initialized) {
                throw PlatformException(
                  code: 'client_not_ready',
                  message: 'ConversationsClient is not initialized',
                );
              }
              final sid = args['sidOrUniqueName'] as String? ?? '';
              if (sid == 'missing') {
                throw PlatformException(
                  code: 'conversation_not_found',
                  message: 'Conversation missing not found',
                );
              }
              return {
                'sid': 'CH_IOS_1',
                'uniqueName': 'ios-chat',
                'friendlyName': 'iOS Chat',
                'attributes': '{"env":"ios"}',
                'status': 'joined',
                'dateCreated': '2026-12-22T07:00:00Z',
                'dateUpdated': '2026-12-22T07:01:00Z',
                'lastMessageDate': '2026-12-22T07:02:00Z',
                'lastMessageIndex': 3,
              };
            case 'getMyConversations':
              if (!initialized) {
                throw PlatformException(
                  code: 'client_not_ready',
                  message: 'ConversationsClient is not initialized',
                );
              }
              return [
                {
                  'sid': 'CH_IOS_1',
                  'uniqueName': 'ios-chat',
                  'friendlyName': 'iOS Chat',
                  'attributes': '{"env":"ios"}',
                  'status': 'joined',
                  'lastMessageIndex': 3,
                },
              ];
            case 'createConversation':
              return {
                'sid': 'CH_IOS_2',
                'uniqueName': args['uniqueName'],
                'friendlyName': args['friendlyName'],
                'attributes': '{"team":"qa"}',
                'status': 'joined',
              };
            case 'joinConversation':
            case 'leaveConversation':
              return null;
            case 'addParticipant':
              return {
                'sid': 'MB_IOS_1',
                'conversationSid': args['conversationSid'],
                'identity': args['identity'],
                'attributes': '{"role":"tester"}',
                'lastReadMessageIndex': 1,
                'lastReadTimestamp': '2026-12-22T07:05:00Z',
              };
            case 'removeParticipant':
              if (args['participantSid'] == 'missing') {
                throw PlatformException(
                  code: 'participant_not_found',
                  message: 'Participant missing not found',
                );
              }
              return null;
            case 'getParticipants':
              return [
                {
                  'sid': 'MB_IOS_1',
                  'conversationSid': args['conversationSid'],
                  'identity': 'ios-alice',
                },
              ];
            case 'sendMessage':
              return {
                'sid': 'IM_IOS_1',
                'conversationSid': args['conversationSid'],
                'author': 'ios-alice',
                'body': args['body'],
                'messageIndex': 4,
                'attributes': '{"urgent":true}',
                'hasMedia': false,
              };
            case 'getMessages':
              return [
                {
                  'sid': 'IM_IOS_1',
                  'conversationSid': args['conversationSid'],
                  'author': 'ios-alice',
                  'body': 'Hello iOS',
                  'messageIndex': 4,
                  'hasMedia': true,
                  'mediaContentType': 'image/png',
                  'mediaSid': 'ME_1',
                  'mediaFilename': 'shot.png',
                  'mediaSize': 2048,
                },
              ];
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(const EventChannel(eventChannelName), null);
  });

  group('twilio_conversations_chat iOS MethodChannel contract', () {
    final plugin = TwilioConversations.instance;

    test('all 14 methods match iOS Swift signatures and serialization', () async {
      expect(await plugin.getPlatformVersion(), 'iOS 18.2');

      await plugin.initialize('jwt-token-1');
      await plugin.updateToken('jwt-token-2');

      final created = await plugin.createConversation(
        friendlyName: 'QA Room',
        uniqueName: 'qa-room',
        attributes: {'team': 'qa'},
      );
      expect(created.sid, 'CH_IOS_2');
      expect(created.friendlyName, 'QA Room');
      expect(created.attributes, {'team': 'qa'});
      expect(created.status, TwilioConversationStatus.joined);

      final fetched = await plugin.getConversation('ios-chat');
      expect(fetched.sid, 'CH_IOS_1');
      expect(fetched.lastMessageIndex, 3);
      expect(fetched.lastMessageDate, DateTime.utc(2026, 12, 22, 7, 2));

      final mine = await plugin.getMyConversations();
      expect(mine.length, 1);

      await plugin.joinConversation('CH_IOS_1');
      await plugin.leaveConversation('CH_IOS_1');

      final added = await plugin.addParticipant(
        'CH_IOS_1',
        'ios-alice',
        attributes: {'role': 'tester'},
      );
      expect(added.sid, 'MB_IOS_1');
      expect(added.attributes, {'role': 'tester'});

      final participants = await plugin.getParticipants('CH_IOS_1');
      expect(participants.single.identity, 'ios-alice');

      final sent = await plugin.sendMessage(
        'CH_IOS_1',
        'Hello iOS',
        attributes: {'urgent': true},
      );
      expect(sent.sid, 'IM_IOS_1');
      expect(sent.messageIndex, 4);
      expect(sent.attributes, {'urgent': true});

      final messages = await plugin.getMessages('CH_IOS_1', count: 25);
      expect(messages.single.hasMedia, isTrue);
      expect(messages.single.mediaSize, 2048);
      expect(messages.single.mediaFilename, 'shot.png');

      await plugin.removeParticipant('CH_IOS_1', 'MB_IOS_1');
      await plugin.shutdown();

      expect(calls.map((c) => c.method).toList(), [
        'getPlatformVersion',
        'initialize',
        'updateToken',
        'createConversation',
        'getConversation',
        'getMyConversations',
        'joinConversation',
        'leaveConversation',
        'addParticipant',
        'getParticipants',
        'sendMessage',
        'getMessages',
        'removeParticipant',
        'shutdown',
      ]);
    });

    test('maps iOS PlatformException codes to TwilioConversationException', () async {
      await expectLater(
        plugin.initialize('   '),
        throwsA(
          isA<TwilioConversationException>().having(
            (e) => e.code,
            'code',
            TwilioErrorCodes.authenticationError,
          ),
        ),
      );

      await expectLater(
        plugin.getMyConversations(),
        throwsA(
          isA<TwilioConversationException>().having(
            (e) => e.code,
            'code',
            TwilioErrorCodes.clientNotReady,
          ),
        ),
      );

      await plugin.initialize('valid-jwt');

      await expectLater(
        plugin.getConversation('missing'),
        throwsA(
          isA<TwilioConversationException>().having(
            (e) => e.code,
            'code',
            TwilioErrorCodes.conversationNotFound,
          ),
        ),
      );

      await expectLater(
        plugin.removeParticipant('CH_IOS_1', 'missing'),
        throwsA(
          isA<TwilioConversationException>().having(
            (e) => e.code,
            'code',
            TwilioErrorCodes.participantNotFound,
          ),
        ),
      );
    });
  });

  group('twilio_conversations_chat iOS EventChannel parsing', () {
    test('parses all iOS ConversationsClientManager delegate events', () async {
      final received = <TwilioConversationEvent>[];
      final sub = TwilioConversations.instance.events.listen(received.add);

      final payloads = <Map<String, dynamic>>[
        {'eventType': 'clientReady', 'data': {'status': 'completed'}},
        {
          'eventType': 'clientConnectionStateChanged',
          'data': {'connectionState': 'connected'},
        },
        // iOS emits "synchronizing" during .started / .conversationsListCompleted.
        {
          'eventType': 'clientConnectionStateChanged',
          'data': {'connectionState': 'synchronizing'},
        },
        {
          'eventType': 'clientConnectionStateChanged',
          'data': {'connectionState': 'error'},
        },
        {'eventType': 'clientTokenAboutToExpire', 'data': <String, dynamic>{}},
        {'eventType': 'clientTokenExpired', 'data': <String, dynamic>{}},
        {
          'eventType': 'conversationAdded',
          'data': {'sid': 'CH1', 'status': 'joined'},
        },
        {
          'eventType': 'conversationRemoved',
          'data': {'conversationSid': 'CH1'},
        },
        {
          'eventType': 'conversationUpdated',
          'data': {'sid': 'CH1', 'status': 'joined', 'reason': '1'},
        },
        {
          'eventType': 'conversationJoined',
          'data': {'sid': 'CH1', 'status': 'joined'},
        },
        {
          'eventType': 'conversationLeft',
          'data': {'conversationSid': 'CH1'},
        },
        {
          'eventType': 'participantJoined',
          'data': {'sid': 'MB1', 'conversationSid': 'CH1', 'identity': 'bob'},
        },
        {
          'eventType': 'participantLeft',
          'data': {'conversationSid': 'CH1', 'participantSid': 'MB1'},
        },
        {
          'eventType': 'participantUpdated',
          'data': {
            'sid': 'MB1',
            'conversationSid': 'CH1',
            'identity': 'bob',
            'reason': '2',
          },
        },
        {
          'eventType': 'messageAdded',
          'data': {
            'sid': 'IM1',
            'conversationSid': 'CH1',
            'body': 'hi',
            'messageIndex': 0,
          },
        },
        {
          'eventType': 'messageRemoved',
          'data': {'conversationSid': 'CH1', 'messageSid': 'IM1'},
        },
        {
          'eventType': 'messageUpdated',
          'data': {
            'sid': 'IM1',
            'conversationSid': 'CH1',
            'body': 'edited',
            'reason': '1',
          },
        },
        {
          'eventType': 'typingStarted',
          'data': {
            'conversationSid': 'CH1',
            'participantSid': 'MB1',
            'identity': 'bob',
          },
        },
        {
          'eventType': 'typingEnded',
          'data': {
            'conversationSid': 'CH1',
            'participantSid': 'MB1',
            'identity': 'bob',
          },
        },
        {
          'eventType': 'userUpdated',
          'data': {
            'identity': 'bob',
            'friendlyName': 'Bob',
            'reason': '1',
          },
        },
        {
          'eventType': 'error',
          'data': {
            'code': 'synchronization_failed',
            'message': 'Sync failed',
            'details': {'code': 50000},
          },
        },
        {'eventType': 'customFutureEvent', 'data': {'k': 'v'}},
      ];

      for (final p in payloads) {
        await emitNativeEvent(p);
      }
      await pumpEventQueue();
      await sub.cancel();

      expect(received.length, payloads.length);
      expect(
        (received[0] as ClientReadyEvent).status,
        TwilioClientSynchronizationStatus.completed,
      );
      expect(
        (received[1] as ClientConnectionStateChangedEvent).connectionState,
        TwilioConnectionState.connected,
      );
      expect(
        (received[2] as ClientConnectionStateChangedEvent).connectionState,
        TwilioConnectionState.synchronizing,
      );
      expect(
        (received[3] as ClientConnectionStateChangedEvent).connectionState,
        TwilioConnectionState.error,
      );
      expect(received[4], isA<ClientTokenAboutToExpireEvent>());
      expect(received[5], isA<ClientTokenExpiredEvent>());
      expect(received[6], isA<ConversationAddedEvent>());
      expect(received[7], isA<ConversationRemovedEvent>());
      expect(received[8], isA<ConversationUpdatedEvent>());
      expect(received[9], isA<ConversationJoinedEvent>());
      expect(received[10], isA<ConversationLeftEvent>());
      expect(received[11], isA<ParticipantJoinedEvent>());
      expect(received[12], isA<ParticipantLeftEvent>());
      expect(received[13], isA<ParticipantUpdatedEvent>());
      expect(received[14], isA<MessageAddedEvent>());
      expect(received[15], isA<MessageRemovedEvent>());
      expect(received[16], isA<MessageUpdatedEvent>());
      expect(received[17], isA<TypingStartedEvent>());
      expect(received[18], isA<TypingEndedEvent>());
      expect(received[19], isA<UserUpdatedEvent>());
      expect(received[20], isA<TwilioErrorEvent>());
      expect(received[21], isA<UnknownEvent>());
    });
  });
}
