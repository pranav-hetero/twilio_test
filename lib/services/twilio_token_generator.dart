import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Generates Twilio Fine-Grained Access (FPA) JWT Access Tokens locally for
/// QA/testing inside the test harness app.
///
/// Do not embed raw Twilio API secrets in production client apps; this helper
/// exists specifically for testing plugins with developer credentials.
class TwilioTokenGenerator {
  TwilioTokenGenerator._();

  static final Random _random = Random.secure();

  /// Generates a signed HS256 Twilio Access Token JWT.
  static String generateToken({
    required String accountSid,
    required String apiKeySid,
    required String apiKeySecret,
    required String identity,
    String? videoRoomName,
    bool includeVideoGrant = false,
    String? chatServiceSid,
    bool includeChatGrant = false,
    int ttlSeconds = 3600,
    DateTime? now,
  }) {
    final trimmedAccountSid = accountSid.trim();
    final trimmedApiKeySid = apiKeySid.trim();
    final trimmedSecret = apiKeySecret.trim();
    final trimmedIdentity = identity.trim();

    if (trimmedAccountSid.isEmpty) {
      throw ArgumentError('Account SID is required');
    }
    if (trimmedApiKeySid.isEmpty) {
      throw ArgumentError('API Key SID is required');
    }
    if (trimmedSecret.isEmpty) {
      throw ArgumentError('API Key Secret is required');
    }
    if (trimmedIdentity.isEmpty) {
      throw ArgumentError('Identity is required');
    }
    if (!includeVideoGrant && !includeChatGrant) {
      throw ArgumentError('At least one grant (video or chat) is required');
    }
    if (ttlSeconds < 1 || ttlSeconds > 86400) {
      throw ArgumentError('TTL must be between 1 and 86400 seconds');
    }

    final trimmedServiceSid = chatServiceSid?.trim() ?? '';
    if (includeChatGrant && trimmedServiceSid.isEmpty) {
      throw ArgumentError(
        'Conversations Service SID (IS...) is required for Chat grants',
      );
    }

    final issuedAt =
        (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
    final nonce = _random.nextInt(1 << 30);

    final header = <String, dynamic>{
      'typ': 'JWT',
      'alg': 'HS256',
      'cty': 'twilio-fpa;v=1',
    };

    final grants = <String, dynamic>{'identity': trimmedIdentity};
    if (includeVideoGrant) {
      final trimmedRoom = videoRoomName?.trim() ?? '';
      grants['video'] = <String, dynamic>{
        if (trimmedRoom.isNotEmpty) 'room': trimmedRoom,
      };
    }
    if (includeChatGrant) {
      grants['chat'] = <String, dynamic>{'service_sid': trimmedServiceSid};
    }

    final payload = <String, dynamic>{
      'jti': '$trimmedApiKeySid-$issuedAt-$nonce',
      'iss': trimmedApiKeySid,
      'sub': trimmedAccountSid,
      'iat': issuedAt,
      'nbf': issuedAt,
      'exp': issuedAt + ttlSeconds,
      'grants': grants,
    };

    final encodedHeader = _base64UrlNoPadding(
      utf8.encode(jsonEncode(header)),
    );
    final encodedPayload = _base64UrlNoPadding(
      utf8.encode(jsonEncode(payload)),
    );
    final signingInput = '$encodedHeader.$encodedPayload';

    final hmac = Hmac(sha256, utf8.encode(trimmedSecret));
    final digest = hmac.convert(utf8.encode(signingInput));
    final encodedSignature = _base64UrlNoPadding(digest.bytes);

    return '$signingInput.$encodedSignature';
  }

  /// Generates a Twilio Video Access Token JWT.
  static String generateVideoToken({
    required String accountSid,
    required String apiKeySid,
    required String apiKeySecret,
    required String identity,
    String? roomName,
    int ttlSeconds = 3600,
    DateTime? now,
  }) {
    return generateToken(
      accountSid: accountSid,
      apiKeySid: apiKeySid,
      apiKeySecret: apiKeySecret,
      identity: identity,
      videoRoomName: roomName,
      includeVideoGrant: true,
      ttlSeconds: ttlSeconds,
      now: now,
    );
  }

  /// Generates a Twilio Conversations (`ChatGrant`) Access Token JWT.
  static String generateChatToken({
    required String accountSid,
    required String apiKeySid,
    required String apiKeySecret,
    required String identity,
    required String chatServiceSid,
    int ttlSeconds = 3600,
    DateTime? now,
  }) {
    return generateToken(
      accountSid: accountSid,
      apiKeySid: apiKeySid,
      apiKeySecret: apiKeySecret,
      identity: identity,
      chatServiceSid: chatServiceSid,
      includeChatGrant: true,
      ttlSeconds: ttlSeconds,
      now: now,
    );
  }

  static String _base64UrlNoPadding(List<int> bytes) {
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}
