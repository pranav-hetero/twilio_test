import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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
  String _defaultRoomName;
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
       _identity = identity,
       _defaultRoomName = defaultRoomName {
    if (hasVideoCredentials) {
      generateVideoToken(roomName: _defaultRoomName);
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
  String get defaultRoomName => _defaultRoomName;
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

  /// Loads credentials from bundled `env.json` as a fallback when launched
  /// without `--dart-define-from-file=env.json` (e.g., from Xcode directly).
  Future<void> loadFromEnvAsset({AssetBundle? bundle}) async {
    try {
      final raw = await (bundle ?? rootBundle).loadString('env.json');
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;

      String pick(String current, String key) {
        if (current.trim().isNotEmpty) return current;
        final val = decoded[key]?.toString().trim() ?? '';
        return val;
      }

      final nextAccountSid = pick(_accountSid, 'TWILIO_ACCOUNT_SID');
      final nextApiKeySid = pick(_apiKeySid, 'TWILIO_API_KEY_SID');
      final nextApiSecret = pick(_apiKeySecret, 'TWILIO_API_SECRET');
      final nextServiceSid = pick(
        _chatServiceSid,
        'TWILIO_CONVERSATIONS_SERVICE_SID',
      );
      final jsonIdentity =
          decoded['TWILIO_IDENTITY']?.toString().trim() ?? '';
      final nextIdentity =
          _identity == 'ios-tester' && jsonIdentity.isNotEmpty
              ? jsonIdentity
              : _identity;
      final jsonRoom = decoded['TWILIO_ROOM_NAME']?.toString().trim() ?? '';
      final nextRoom =
          _defaultRoomName == 'ios-test-room' && jsonRoom.isNotEmpty
              ? jsonRoom
              : _defaultRoomName;

      final changed =
          nextAccountSid != _accountSid ||
          nextApiKeySid != _apiKeySid ||
          nextApiSecret != _apiKeySecret ||
          nextServiceSid != _chatServiceSid ||
          nextIdentity != _identity ||
          nextRoom != _defaultRoomName;

      if (!changed) return;

      _accountSid = nextAccountSid;
      _apiKeySid = nextApiKeySid;
      _apiKeySecret = nextApiSecret;
      _chatServiceSid = nextServiceSid;
      _identity = nextIdentity;
      _defaultRoomName = nextRoom;

      if (hasVideoCredentials && _lastGeneratedVideoToken == null) {
        _lastGeneratedVideoToken = TwilioTokenGenerator.generateVideoToken(
          accountSid: _accountSid,
          apiKeySid: _apiKeySid,
          apiKeySecret: _apiKeySecret,
          identity: _identity,
          roomName: _defaultRoomName,
          ttlSeconds: _ttlSeconds,
        );
      }
      if (hasChatCredentials && _lastGeneratedChatToken == null) {
        _lastGeneratedChatToken = TwilioTokenGenerator.generateChatToken(
          accountSid: _accountSid,
          apiKeySid: _apiKeySid,
          apiKeySecret: _apiKeySecret,
          identity: _identity,
          chatServiceSid: _chatServiceSid,
          ttlSeconds: _ttlSeconds,
        );
      }

      _lastError = null;
      notifyListeners();
    } catch (_) {
      // env.json asset is optional; ignore if absent or invalid.
    }
  }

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
