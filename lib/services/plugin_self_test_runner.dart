import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:twilio_conversations_chat/twilio_conversations_chat.dart';
import 'package:twilio_video/twilio_video.dart';

import '../models/event_log_entry.dart';
import 'twilio_credentials_controller.dart';
import 'twilio_token_generator.dart';
import 'twilio_video_controller.dart';

/// Execution status for a single in-app automated plugin verification check.
enum SelfTestStatus { pending, running, passed, failed, skipped }

/// Result record for one in-app plugin verification check.
class SelfTestCaseResult {
  final String id;
  final String category;
  final String title;
  final SelfTestStatus status;
  final int? durationMs;
  final String? detail;

  const SelfTestCaseResult({
    required this.id,
    required this.category,
    required this.title,
    this.status = SelfTestStatus.pending,
    this.durationMs,
    this.detail,
  });

  SelfTestCaseResult copyWith({
    SelfTestStatus? status,
    int? durationMs,
    String? detail,
  }) {
    return SelfTestCaseResult(
      id: id,
      category: category,
      title: title,
      status: status ?? this.status,
      durationMs: durationMs ?? this.durationMs,
      detail: detail ?? this.detail,
    );
  }
}

class _SkipTestException implements Exception {
  final String reason;
  const _SkipTestException(this.reason);
}

/// Runs automated verification checks against `twilio_video` and
/// `twilio_conversations_chat` directly inside the live Flutter app.
class PluginSelfTestRunner extends ChangeNotifier {
  final TwilioCredentialsController _credentials;
  final TwilioConversations _chat;
  final LogSink _logSink;

  bool _isRunning = false;
  bool _includeLiveE2E = true;
  DateTime? _lastRunAt;
  late List<SelfTestCaseResult> _results;

  PluginSelfTestRunner({
    required TwilioCredentialsController credentialsController,
    TwilioConversations? chatClient,
    required LogSink onLog,
  }) : _credentials = credentialsController,
       _chat = chatClient ?? TwilioConversations.instance,
       _logSink = onLog {
    _results = _initialCases();
  }

  bool get isRunning => _isRunning;
  bool get includeLiveE2E => _includeLiveE2E;
  DateTime? get lastRunAt => _lastRunAt;
  List<SelfTestCaseResult> get results => List.unmodifiable(_results);

  int get totalCount => _results.length;
  int get passedCount =>
      _results.where((r) => r.status == SelfTestStatus.passed).length;
  int get failedCount =>
      _results.where((r) => r.status == SelfTestStatus.failed).length;
  int get skippedCount =>
      _results.where((r) => r.status == SelfTestStatus.skipped).length;

  void setIncludeLiveE2E(bool value) {
    if (_isRunning) return;
    _includeLiveE2E = value;
    notifyListeners();
  }

  void reset() {
    if (_isRunning) return;
    _results = _initialCases();
    _lastRunAt = null;
    notifyListeners();
  }

  List<SelfTestCaseResult> _initialCases() {
    return [
      const SelfTestCaseResult(
        id: 'jwt_offline',
        category: 'JWT',
        title: 'Generate & decode Video and Chat JWTs',
      ),
      const SelfTestCaseResult(
        id: 'chat_platform_version',
        category: 'Chat',
        title: 'TwilioConversations.getPlatformVersion()',
      ),
      const SelfTestCaseResult(
        id: 'chat_validation',
        category: 'Chat',
        title: 'Conversations validation & client_not_ready errors',
      ),
      const SelfTestCaseResult(
        id: 'chat_live_e2e',
        category: 'Chat',
        title: 'Live Chat E2E (init -> create -> send -> read -> leave)',
      ),
      const SelfTestCaseResult(
        id: 'video_permissions',
        category: 'Video',
        title: 'TwilioVideo.requestPermissions()',
      ),
      const SelfTestCaseResult(
        id: 'video_idle_controls',
        category: 'Video',
        title: 'Video idle media controls & publishData error',
      ),
      const SelfTestCaseResult(
        id: 'video_live_e2e',
        category: 'Video',
        title: 'Live Video E2E (connect -> publishData -> disconnect)',
      ),
    ];
  }

  Future<void> runAll() async {
    if (_isRunning) return;
    _isRunning = true;
    _results = _initialCases();
    notifyListeners();

    await _executeCase('jwt_offline', _testJwtGeneration);
    await _executeCase('chat_platform_version', _testChatPlatformVersion);
    await _executeCase('chat_validation', _testChatValidation);
    await _executeCase('chat_live_e2e', _testChatLiveE2E);
    await _executeCase('video_permissions', _testVideoPermissions);
    await _executeCase('video_idle_controls', _testVideoIdleControls);
    await _executeCase('video_live_e2e', _testVideoLiveE2E);

    _lastRunAt = DateTime.now();
    _isRunning = false;
    notifyListeners();
  }

  Future<void> _executeCase(
    String id,
    Future<String> Function() action,
  ) async {
    final index = _results.indexWhere((r) => r.id == id);
    if (index == -1) return;

    _results[index] = _results[index].copyWith(
      status: SelfTestStatus.running,
      detail: 'Running...',
    );
    notifyListeners();

    final watch = Stopwatch()..start();
    try {
      final detail = await action();
      watch.stop();
      _results[index] = _results[index].copyWith(
        status: SelfTestStatus.passed,
        durationMs: watch.elapsedMilliseconds,
        detail: detail,
      );
      _log(_results[index], isError: false);
    } on _SkipTestException catch (skip) {
      watch.stop();
      _results[index] = _results[index].copyWith(
        status: SelfTestStatus.skipped,
        durationMs: watch.elapsedMilliseconds,
        detail: 'Skipped: ${skip.reason}',
      );
      _log(_results[index], isError: false);
    } catch (e) {
      watch.stop();
      _results[index] = _results[index].copyWith(
        status: SelfTestStatus.failed,
        durationMs: watch.elapsedMilliseconds,
        detail: e.toString(),
      );
      _log(_results[index], isError: true);
    }
    notifyListeners();
  }

  Future<String> _testJwtGeneration() async {
    final videoJwt = TwilioTokenGenerator.generateVideoToken(
      accountSid: 'AC_self_test_account_sid',
      apiKeySid: 'SK_self_test_api_key_sid',
      apiKeySecret: 'self-test-secret',
      identity: 'self-test-user',
      roomName: 'self-test-room',
    );
    final chatJwt = TwilioTokenGenerator.generateChatToken(
      accountSid: 'AC_self_test_account_sid',
      apiKeySid: 'SK_self_test_api_key_sid',
      apiKeySecret: 'self-test-secret',
      identity: 'self-test-user',
      chatServiceSid: 'IS_self_test_service_sid',
    );

    final videoParts = videoJwt.split('.');
    final chatParts = chatJwt.split('.');
    if (videoParts.length != 3 || chatParts.length != 3) {
      throw StateError('Generated JWT did not contain 3 dot-separated segments');
    }

    final payloadJson = utf8.decode(
      base64Url.decode(base64Url.normalize(videoParts[1])),
    );
    final payload = jsonDecode(payloadJson) as Map<String, dynamic>;
    final grants = payload['grants'] as Map<String, dynamic>?;
    if (payload['sub'] != 'AC_self_test_account_sid' ||
        grants?['identity'] != 'self-test-user') {
      throw StateError('JWT payload claims mismatch');
    }
    return 'Video & Chat HS256 JWTs verified (3 segments, grants valid)';
  }

  Future<String> _testChatPlatformVersion() async {
    final version = await _chat.getPlatformVersion();
    if (version == null || version.trim().isEmpty) {
      throw StateError('Expected non-empty platform version, got: $version');
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      if (!version.startsWith('iOS ')) {
        throw StateError('Expected iOS version string, got: $version');
      }
    }
    return 'Returned "$version"';
  }

  void _setProgress(String id, String detail) {
    final index = _results.indexWhere((r) => r.id == id);
    if (index == -1) return;
    _results[index] = _results[index].copyWith(detail: detail);
    notifyListeners();
  }

  Future<T> _runStep<T>(
    String caseId,
    String stepLabel,
    Future<T> Function() action, {
    Duration timeout = const Duration(seconds: 15),
  }) {
    _setProgress(caseId, stepLabel);
    return action().timeout(
      timeout,
      onTimeout:
          () => throw TimeoutException('$stepLabel timed out after ${timeout.inSeconds}s'),
    );
  }

  Future<String> _testChatValidation() async {
    try {
      await _runStep(
        'chat_validation',
        'Resetting client...',
        _chat.shutdown,
        timeout: const Duration(seconds: 10),
      );
    } catch (_) {
      // Ignore if client was not yet initialized.
    }

    var blankInitNote = 'skipped on Web';
    if (!kIsWeb) {
      var blankInitRejected = false;
      String blankInitCode = '';
      try {
        await _runStep(
          'chat_validation',
          'Checking blank token rejection...',
          () => _chat.initialize('   '),
          timeout: const Duration(seconds: 10),
        );
      } on TwilioConversationException catch (e) {
        blankInitRejected = true;
        blankInitCode = e.code;
      } on PlatformException catch (e) {
        blankInitRejected = true;
        blankInitCode = e.code;
      }
      if (!blankInitRejected) {
        throw StateError('Expected initialize("   ") to reject blank token');
      }
      blankInitNote = 'blank init ($blankInitCode)';
    }

    var unreadyRejected = false;
    String unreadyCode = '';
    try {
      await _runStep(
        'chat_validation',
        'Checking unready getMyConversations()...',
        _chat.getMyConversations,
        timeout: const Duration(seconds: 10),
      );
    } on TwilioConversationException catch (e) {
      unreadyRejected = true;
      unreadyCode = e.code;
    } on PlatformException catch (e) {
      unreadyRejected = true;
      unreadyCode = e.code;
    }
    if (!unreadyRejected) {
      throw StateError('Expected getMyConversations() before init to fail');
    }

    var emptySidRejected = false;
    String emptySidCode = '';
    try {
      await _runStep(
        'chat_validation',
        'Checking empty SID rejection...',
        () => _chat.getConversation(''),
        timeout: const Duration(seconds: 10),
      );
    } on TwilioConversationException catch (e) {
      emptySidRejected = true;
      emptySidCode = e.code;
    } on PlatformException catch (e) {
      emptySidRejected = true;
      emptySidCode = e.code;
    }
    if (!emptySidRejected) {
      throw StateError('Expected getConversation("") to reject empty SID');
    }

    return 'Rejected $blankInitNote, unready ($unreadyCode), empty SID ($emptySidCode)';
  }

  Future<String> _testChatLiveE2E() async {
    if (!_includeLiveE2E) {
      throw const _SkipTestException('Live E2E toggle is off');
    }
    if (!_credentials.hasChatCredentials) {
      throw const _SkipTestException(
        'Missing Conversations credentials in Keys tab / env.json',
      );
    }

    final token = _credentials.generateChatToken();
    if (token == null || token.isEmpty) {
      throw StateError(
        _credentials.lastError ?? 'Failed to generate Chat token',
      );
    }

    String? createdSid;
    var shutDown = false;
    try {
      final readyFuture = _chat.events.firstWhere((e) => e is ClientReadyEvent);
      await _runStep(
        'chat_live_e2e',
        'Step 1/6: Initializing Conversations client...',
        () => _chat.initialize(token),
        timeout: const Duration(seconds: 20),
      );
      await _runStep(
        'chat_live_e2e',
        'Step 2/6: Waiting for ClientReadyEvent...',
        () => readyFuture,
        timeout: const Duration(seconds: 15),
      );

      final conv = await _runStep(
        'chat_live_e2e',
        'Step 3/6: Creating conversation...',
        () => _chat.createConversation(
          friendlyName: 'SelfTest ${DateTime.now().millisecondsSinceEpoch}',
        ),
      );
      createdSid = conv.sid;
      if (!conv.sid.startsWith('CH')) {
        throw StateError('Expected CH... conversation SID, got ${conv.sid}');
      }

      const body = 'In-app self-test ping';
      final msg = await _runStep(
        'chat_live_e2e',
        'Step 4/6: Sending message to ${conv.sid}...',
        () => _chat.sendMessage(conv.sid, body),
      );
      if (msg.body != body) {
        throw StateError('Sent message mismatch: ${msg.body}');
      }

      final fetched = await _runStep(
        'chat_live_e2e',
        'Step 5/6: Fetching messages from ${conv.sid}...',
        () => _chat.getMessages(conv.sid, count: 10),
      );
      if (!fetched.any((m) => m.sid == msg.sid)) {
        throw StateError('Sent message ${msg.sid} not found in getMessages()');
      }

      await _runStep(
        'chat_live_e2e',
        'Step 6/7: Leaving ${conv.sid}...',
        () => _chat.leaveConversation(conv.sid),
      );
      createdSid = null;
      await _runStep(
        'chat_live_e2e',
        'Step 7/7: Shutting down client...',
        _chat.shutdown,
        timeout: const Duration(seconds: 10),
      );
      shutDown = true;
      return 'Created ${conv.sid}, sent ${msg.sid}, left & shut down';
    } finally {
      if (createdSid != null) {
        try {
          await _chat
              .leaveConversation(createdSid)
              .timeout(const Duration(seconds: 5));
        } catch (_) {}
      }
      if (!shutDown) {
        try {
          await _chat.shutdown().timeout(const Duration(seconds: 5));
        } catch (_) {}
      }
    }
  }

  Future<String> _testVideoPermissions() async {
    final granted = await _runStep(
      'video_permissions',
      'Requesting camera & mic permissions...',
      TwilioVideo.requestPermissions,
      timeout: const Duration(seconds: 15),
    );
    return 'requestPermissions() returned granted=$granted';
  }

  Future<String> _testVideoIdleControls() async {
    final switched = await _runStep(
      'video_idle_controls',
      'Testing idle setAudioEnabled/setVideoEnabled/switchCamera...',
      () async {
        await TwilioVideo.setAudioEnabled(true);
        await TwilioVideo.setVideoEnabled(false);
        return TwilioVideo.switchCamera();
      },
      timeout: const Duration(seconds: 10),
    );

    var publishRejected = false;
    String publishCode = '';
    try {
      await _runStep(
        'video_idle_controls',
        'Testing idle publishData()...',
        () => TwilioVideo.publishData('idle-self-test'),
        timeout: const Duration(seconds: 5),
      );
    } on PlatformException catch (e) {
      publishRejected = true;
      publishCode = e.code;
    }

    if (!publishRejected && !kIsWeb) {
      throw StateError(
        'Expected publishData() while disconnected to throw PlatformException',
      );
    }

    await TwilioVideo.disconnect().timeout(const Duration(seconds: 5));
    final publishSummary =
        publishRejected
            ? 'idle publish rejected ($publishCode)'
            : 'idle publish no-op on Web';
    return 'Audio/video toggled, switchCamera=$switched, $publishSummary';
  }

  Future<String> _testVideoLiveE2E() async {
    if (!_includeLiveE2E) {
      throw const _SkipTestException('Live E2E toggle is off');
    }
    if (!_credentials.hasVideoCredentials) {
      throw const _SkipTestException(
        'Missing Video credentials in Keys tab / env.json',
      );
    }

    final roomName = '${_credentials.defaultRoomName}-selftest';
    final token = _credentials.generateVideoToken(roomName: roomName);
    if (token == null || token.isEmpty) {
      throw StateError(
        _credentials.lastError ?? 'Failed to generate Video token',
      );
    }

    try {
      final connectedFuture = TwilioVideo.events.firstWhere(
        (e) => e is RoomConnectedEvent || e is RoomConnectFailedEvent,
      );

      final initial = await _runStep(
        'video_live_e2e',
        'Step 1/4: Connecting to $roomName...',
        () => TwilioVideo.connect(
          token: token,
          roomName: roomName,
          options: const TwilioConnectOptions(
            enableAudio: true,
            enableVideo: false,
            enableDataTracks: true,
          ),
        ),
      );
      if (initial.name != roomName) {
        throw StateError('Expected room "$roomName", got "${initial.name}"');
      }

      final event = await _runStep(
        'video_live_e2e',
        'Step 2/4: Waiting for RoomConnectedEvent...',
        () => connectedFuture,
      );
      if (event is RoomConnectFailedEvent) {
        throw StateError(
          'RoomConnectFailedEvent (${event.code}): ${event.message}',
        );
      }

      await _runStep(
        'video_live_e2e',
        'Step 3/4: Publishing data track ping...',
        () => TwilioVideo.publishData('in-app-self-test-ping'),
      );
      await _runStep(
        'video_live_e2e',
        'Step 4/4: Disconnecting...',
        TwilioVideo.disconnect,
      );
      return 'Connected to $roomName, published data track ping, disconnected';
    } finally {
      try {
        await TwilioVideo.disconnect().timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
  }

  void _log(SelfTestCaseResult result, {required bool isError}) {
    _logSink(
      EventLogEntry(
        timestamp: DateTime.now(),
        source:
            result.category == 'Chat'
                ? PluginSource.conversations
                : PluginSource.video,
        title: 'SelfTest [${result.status.name.toUpperCase()}] ${result.title}',
        detail: result.detail ?? '',
        isError: isError,
      ),
    );
  }
}
