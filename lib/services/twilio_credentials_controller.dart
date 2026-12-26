import 'package:flutter/foundation.dart';

import 'twilio_token_generator.dart';

const _envAccountSid = String.fromEnvironment('TWILIO_ACCOUNT_SID');
const _envApiKeySid = String.fromEnvironment('TWILIO_API_KEY_SID');
const _envApiSecret = String.fromEnvironment('TWILIO_API_SECRET');
const _envServiceSid = String.fromEnvironment(
  'TWILIO_CONVERSATIONS_SERVICE_SID',
);
const _envIdentity = String.fromEnvironment(
  'TWILIO_IDENTITY',
  defaultValue: 'ios-tester',
);
const _envRoomName = String.fromEnvironment(
  'TWILIO_ROOM_NAME',
  defaultValue: 'ios-test-room',
);

/// Shared Twilio credential state for generating Video & Conversations JWTs
/// directly inside the test app.
class TwilioCredentialsController extends ChangeNotifier {
  String _accountSid;
  String _apiKeySid;
  String _apiKeySecret;
  String _chatServiceSid;
  String _identity;
  int _ttlSeconds = 3600;

  String? _lastGeneratedVideoToken;
  String? _lastGeneratedChatToken;
  String? _lastError;

  TwilioCredentialsController({
    String accountSid = _envAccountSid,
    String apiKeySid = _envApiKeySid,
    String apiKeySecret = _envApiSecret,
    String chatServiceSid = _envServiceSid,
    String identity = _envIdentity,
    String defaultRoomName = _envRoomName,
  }) : _accountSid = accountSid,
       _apiKeySid = apiKeySid,
       _apiKeySecret = apiKeySecret,
       _chatServiceSid = chatServiceSid,
       _identity = identity {
    if (hasVideoCredentials) {
      generateVideoToken(roomName: defaultRoomName);
    }
    if (hasChatCredentials) {
      generateChatToken();
    }
  }

  String get accountSid => _accountSid;
  String get apiKeySid => _apiKeySid;
  String get apiKeySecret => _apiKeySecret;
  String get chatServiceSid => _chatServiceSid;
  String get identity => _identity;
  int get ttlSeconds => _ttlSeconds;
  String? get lastGeneratedVideoToken => _lastGeneratedVideoToken;
  String? get lastGeneratedChatToken => _lastGeneratedChatToken;
  String? get lastError => _lastError;

  bool get hasVideoCredentials =>
      _accountSid.trim().isNotEmpty &&
      _apiKeySid.trim().isNotEmpty &&
      _apiKeySecret.trim().isNotEmpty &&
      _identity.trim().isNotEmpty;

  bool get hasChatCredentials =>
      hasVideoCredentials && _chatServiceSid.trim().isNotEmpty;

  void updateCredentials({
    String? accountSid,
    String? apiKeySid,
    String? apiKeySecret,
    String? chatServiceSid,
    String? identity,
    int? ttlSeconds,
  }) {
    if (accountSid != null) _accountSid = accountSid;
    if (apiKeySid != null) _apiKeySid = apiKeySid;
    if (apiKeySecret != null) _apiKeySecret = apiKeySecret;
    if (chatServiceSid != null) _chatServiceSid = chatServiceSid;
    if (identity != null) _identity = identity;
    if (ttlSeconds != null) _ttlSeconds = ttlSeconds;
    _lastError = null;
    notifyListeners();
  }

  /// Generates a Video JWT and clears or records any validation error.
  String? generateVideoToken({String? roomName}) {
    try {
      final token = TwilioTokenGenerator.generateVideoToken(
        accountSid: _accountSid,
        apiKeySid: _apiKeySid,
        apiKeySecret: _apiKeySecret,
        identity: _identity,
        roomName: roomName,
        ttlSeconds: _ttlSeconds,
      );
      _lastGeneratedVideoToken = token;
      _lastError = null;
      notifyListeners();
      return token;
    } catch (e) {
      _lastError = e.toString();
      notifyListeners();
      return null;
    }
  }

  /// Generates a Conversations (`ChatGrant`) JWT and clears or records any
  /// validation error.
  String? generateChatToken() {
    try {
      final token = TwilioTokenGenerator.generateChatToken(
        accountSid: _accountSid,
        apiKeySid: _apiKeySid,
        apiKeySecret: _apiKeySecret,
        identity: _identity,
        chatServiceSid: _chatServiceSid,
        ttlSeconds: _ttlSeconds,
      );
      _lastGeneratedChatToken = token;
      _lastError = null;
      notifyListeners();
      return token;
    } catch (e) {
      _lastError = e.toString();
      notifyListeners();
      return null;
    }
  }
}
