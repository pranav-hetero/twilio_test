import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twilio_test/services/twilio_credentials_controller.dart';
import 'package:twilio_test/services/twilio_token_generator.dart';

class _InMemoryAssetBundle extends CachingAssetBundle {
  final Map<String, String> _assets;

  _InMemoryAssetBundle(this._assets);

  @override
  Future<ByteData> load(String key) async {
    final value = _assets[key];
    if (value == null) throw StateError('Missing asset $key');
    final bytes = utf8.encode(value);
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }
}

Map<String, dynamic> _decodeJwtPart(String part) {
  final normalized = base64Url.normalize(part);
  final jsonStr = utf8.decode(base64Url.decode(normalized));
  return jsonDecode(jsonStr) as Map<String, dynamic>;
}

void main() {
  const accountSid = 'AC_dummy_account_sid_for_unit_test';
  const apiKeySid = 'SK_dummy_api_key_sid_for_unit_test';
  const apiKeySecret = 'dummy_secret_for_unit_test';
  const serviceSid = 'IS_dummy_service_sid_for_unit_test';

  group('TwilioTokenGenerator', () {
    test('generates valid HS256 Twilio Video JWT with FPA header and grants', () {
      final fixedNow = DateTime.utc(2026, 12, 22, 10, 0, 0);
      final jwt = TwilioTokenGenerator.generateVideoToken(
        accountSid: accountSid,
        apiKeySid: apiKeySid,
        apiKeySecret: apiKeySecret,
        identity: 'ios-user-1',
        roomName: 'ios-room-1',
        ttlSeconds: 1800,
        now: fixedNow,
      );

      final parts = jwt.split('.');
      expect(parts.length, 3);

      final header = _decodeJwtPart(parts[0]);
      expect(header, {'typ': 'JWT', 'alg': 'HS256', 'cty': 'twilio-fpa;v=1'});

      final payload = _decodeJwtPart(parts[1]);
      final expectedIat = fixedNow.millisecondsSinceEpoch ~/ 1000;
      expect(payload['iss'], apiKeySid);
      expect(payload['sub'], accountSid);
      expect(payload['iat'], expectedIat);
      expect(payload['nbf'], expectedIat);
      expect(payload['exp'], expectedIat + 1800);
      expect((payload['jti'] as String).startsWith('$apiKeySid-$expectedIat-'), isTrue);
      expect(payload['grants'], {
        'identity': 'ios-user-1',
        'video': {'room': 'ios-room-1'},
      });

      final expectedSig = base64Url
          .encode(
            Hmac(sha256, utf8.encode(apiKeySecret))
                .convert(utf8.encode('${parts[0]}.${parts[1]}'))
                .bytes,
          )
          .replaceAll('=', '');
      expect(parts[2], expectedSig);
    });

    test('generates valid Twilio Conversations JWT with ChatGrant', () {
      final jwt = TwilioTokenGenerator.generateChatToken(
        accountSid: accountSid,
        apiKeySid: apiKeySid,
        apiKeySecret: apiKeySecret,
        identity: 'chat-user-1',
        chatServiceSid: serviceSid,
      );

      final parts = jwt.split('.');
      expect(parts.length, 3);

      final payload = _decodeJwtPart(parts[1]);
      expect(payload['grants'], {
        'identity': 'chat-user-1',
        'chat': {'service_sid': serviceSid},
      });
    });

    test('validates required inputs and TTL bounds', () {
      expect(
        () => TwilioTokenGenerator.generateVideoToken(
          accountSid: '',
          apiKeySid: apiKeySid,
          apiKeySecret: apiKeySecret,
          identity: 'user',
        ),
        throwsArgumentError,
      );

      expect(
        () => TwilioTokenGenerator.generateChatToken(
          accountSid: accountSid,
          apiKeySid: apiKeySid,
          apiKeySecret: apiKeySecret,
          identity: 'user',
          chatServiceSid: '',
        ),
        throwsArgumentError,
      );

      expect(
        () => TwilioTokenGenerator.generateVideoToken(
          accountSid: accountSid,
          apiKeySid: apiKeySid,
          apiKeySecret: apiKeySecret,
          identity: 'user',
          ttlSeconds: 90000,
        ),
        throwsArgumentError,
      );
    });

    test('TwilioCredentialsController auto-generates tokens on init when keys are set', () {
      final controller = TwilioCredentialsController(
        accountSid: accountSid,
        apiKeySid: apiKeySid,
        apiKeySecret: apiKeySecret,
        chatServiceSid: serviceSid,
        identity: 'auto-user',
        defaultRoomName: 'auto-room',
      );

      expect(controller.lastGeneratedVideoToken, isNotNull);
      expect(controller.lastGeneratedChatToken, isNotNull);

      final videoPayload = _decodeJwtPart(
        controller.lastGeneratedVideoToken!.split('.')[1],
      );
      expect(videoPayload['grants'], {
        'identity': 'auto-user',
        'video': {'room': 'auto-room'},
      });

      final chatPayload = _decodeJwtPart(
        controller.lastGeneratedChatToken!.split('.')[1],
      );
      expect(chatPayload['grants'], {
        'identity': 'auto-user',
        'chat': {'service_sid': serviceSid},
      });
    });

    test('loadFromEnvAsset populates credentials and generates tokens when launched without dart-define', () async {
      final controller = TwilioCredentialsController(
        accountSid: '',
        apiKeySid: '',
        apiKeySecret: '',
        chatServiceSid: '',
      );
      expect(controller.hasVideoCredentials, isFalse);

      final bundle = _InMemoryAssetBundle({
        'env.json': jsonEncode({
          'TWILIO_ACCOUNT_SID': accountSid,
          'TWILIO_API_KEY_SID': apiKeySid,
          'TWILIO_API_SECRET': apiKeySecret,
          'TWILIO_CONVERSATIONS_SERVICE_SID': serviceSid,
          'TWILIO_IDENTITY': 'ios-device-tester',
          'TWILIO_ROOM_NAME': 'ios-device-room',
        }),
      });

      await controller.loadFromEnvAsset(bundle: bundle);

      expect(controller.accountSid, accountSid);
      expect(controller.identity, 'ios-device-tester');
      expect(controller.defaultRoomName, 'ios-device-room');
      expect(controller.lastGeneratedVideoToken, isNotNull);
      expect(controller.lastGeneratedChatToken, isNotNull);
    });
  });
}
