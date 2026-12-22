import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:twilio_conversations_chat/twilio_conversations_chat.dart';

import '../models/event_log_entry.dart';
import 'twilio_video_controller.dart';

/// Controller wrapping all 14 [TwilioConversations] methods and event stream.
class TwilioChatController extends ChangeNotifier {
  final TwilioConversations _client;
  final LogSink _logSink;
  StreamSubscription<TwilioConversationEvent>? _subscription;

  String? _platformVersion;
  bool _isInitialized = false;
  TwilioClientSynchronizationStatus _syncStatus =
      TwilioClientSynchronizationStatus.unknown;
  TwilioConnectionState _connectionState = TwilioConnectionState.unknown;
  final List<TwilioConversation> _conversations = [];
  TwilioConversation? _selectedConversation;
  final List<TwilioParticipant> _participants = [];
  final List<TwilioMessage> _messages = [];
  final Set<String> _typingIdentities = {};
  bool _isBusy = false;
  String? _lastError;
  String? _lastStatusMessage;

  TwilioChatController({
    TwilioConversations? client,
    required LogSink onLog,
  }) : _client = client ?? TwilioConversations.instance,
       _logSink = onLog {
    _subscription = _client.events.listen(
      _handleEvent,
      onError: (Object error) {
        _setError('Event stream error: $error');
      },
    );
  }

  String? get platformVersion => _platformVersion;
  bool get isInitialized => _isInitialized;
  TwilioClientSynchronizationStatus get syncStatus => _syncStatus;
  TwilioConnectionState get connectionState => _connectionState;
  List<TwilioConversation> get conversations =>
      List.unmodifiable(_conversations);
  TwilioConversation? get selectedConversation => _selectedConversation;
  List<TwilioParticipant> get participants => List.unmodifiable(_participants);
  List<TwilioMessage> get messages => List.unmodifiable(_messages);
  Set<String> get typingIdentities => Set.unmodifiable(_typingIdentities);
  bool get isBusy => _isBusy;
  String? get lastError => _lastError;
  String? get lastStatusMessage => _lastStatusMessage;

  Future<String?> fetchPlatformVersion() async {
    return _runGuarded<String?>('getPlatformVersion', () async {
      final version = await _client.getPlatformVersion();
      _platformVersion = version;
      _lastStatusMessage = 'Platform: ${version ?? 'unknown'}';
      _log('getPlatformVersion', version ?? 'null');
      return version;
    }, fallback: null);
  }

  Future<void> initialize(String token) async {
    await _runGuarded<void>('initialize', () async {
      await _client.initialize(token);
      _isInitialized = true;
      _lastStatusMessage = 'Client initialized';
      _log('initialize', 'Initialized Conversations client');
    }, fallback: null);
  }

  Future<void> updateToken(String token) async {
    await _runGuarded<void>('updateToken', () async {
      await _client.updateToken(token);
      _lastStatusMessage = 'Access token updated';
      _log('updateToken', 'Updated client token');
    }, fallback: null);
  }

  Future<void> shutdown() async {
    await _runGuarded<void>('shutdown', () async {
      await _client.shutdown();
      _isInitialized = false;
      _syncStatus = TwilioClientSynchronizationStatus.unknown;
      _connectionState = TwilioConnectionState.disconnected;
      _conversations.clear();
      _selectedConversation = null;
      _participants.clear();
      _messages.clear();
      _typingIdentities.clear();
      _lastStatusMessage = 'Client shut down';
      _log('shutdown', 'Shut down Conversations client');
    }, fallback: null);
  }

  Future<TwilioConversation?> getConversation(String sidOrUniqueName) async {
    return _runGuarded<TwilioConversation?>('getConversation', () async {
      final conv = await _client.getConversation(sidOrUniqueName);
      _upsertConversation(conv);
      _selectedConversation = conv;
      _lastStatusMessage = 'Loaded ${conv.friendlyName ?? conv.sid}';
      _log('getConversation', conv.toString());
      return conv;
    }, fallback: null);
  }

  Future<List<TwilioConversation>> getMyConversations() async {
    return _runGuarded<List<TwilioConversation>>(
      'getMyConversations',
      () async {
        final list = await _client.getMyConversations();
        _conversations
          ..clear()
          ..addAll(list);
        _lastStatusMessage = 'Loaded ${list.length} conversation(s)';
        _log('getMyConversations', 'count=${list.length}');
        return list;
      },
      fallback: const [],
    );
  }

  Future<TwilioConversation?> createConversation({
    String? friendlyName,
    String? uniqueName,
    Map<String, dynamic>? attributes,
  }) async {
    return _runGuarded<TwilioConversation?>('createConversation', () async {
      final conv = await _client.createConversation(
        friendlyName:
            friendlyName?.trim().isEmpty == true ? null : friendlyName?.trim(),
        uniqueName:
            uniqueName?.trim().isEmpty == true ? null : uniqueName?.trim(),
        attributes: attributes,
      );
      _upsertConversation(conv);
      _selectedConversation = conv;
      _lastStatusMessage = 'Created ${conv.sid}';
      _log('createConversation', conv.toString());
      return conv;
    }, fallback: null);
  }

  Future<void> joinConversation(String conversationSid) async {
    await _runGuarded<void>('joinConversation', () async {
      await _client.joinConversation(conversationSid);
      _lastStatusMessage = 'Joined $conversationSid';
      _log('joinConversation', conversationSid);
    }, fallback: null);
  }

  Future<void> leaveConversation(String conversationSid) async {
    await _runGuarded<void>('leaveConversation', () async {
      await _client.leaveConversation(conversationSid);
      _lastStatusMessage = 'Left $conversationSid';
      _log('leaveConversation', conversationSid);
    }, fallback: null);
  }

  Future<TwilioParticipant?> addParticipant(
    String conversationSid,
    String identity, {
    Map<String, dynamic>? attributes,
  }) async {
    return _runGuarded<TwilioParticipant?>('addParticipant', () async {
      final p = await _client.addParticipant(
        conversationSid,
        identity,
        attributes: attributes,
      );
      _upsertParticipant(p);
      _lastStatusMessage = 'Added participant ${p.identity ?? p.sid}';
      _log('addParticipant', p.toString());
      return p;
    }, fallback: null);
  }

  Future<void> removeParticipant(
    String conversationSid,
    String participantSid,
  ) async {
    await _runGuarded<void>('removeParticipant', () async {
      await _client.removeParticipant(conversationSid, participantSid);
      _participants.removeWhere((p) => p.sid == participantSid);
      _lastStatusMessage = 'Removed participant $participantSid';
      _log('removeParticipant', '$conversationSid / $participantSid');
    }, fallback: null);
  }

  Future<List<TwilioParticipant>> getParticipants(
    String conversationSid,
  ) async {
    return _runGuarded<List<TwilioParticipant>>(
      'getParticipants',
      () async {
        final list = await _client.getParticipants(conversationSid);
        _participants
          ..clear()
          ..addAll(list);
        _lastStatusMessage = 'Loaded ${list.length} participant(s)';
        _log('getParticipants', 'conv=$conversationSid count=${list.length}');
        return list;
      },
      fallback: const [],
    );
  }

  Future<TwilioMessage?> sendMessage(
    String conversationSid,
    String body, {
    Map<String, dynamic>? attributes,
  }) async {
    return _runGuarded<TwilioMessage?>('sendMessage', () async {
      final msg = await _client.sendMessage(
        conversationSid,
        body,
        attributes: attributes,
      );
      _upsertMessage(msg);
      _lastStatusMessage = 'Sent message #${msg.messageIndex}';
      _log('sendMessage', msg.toString());
      return msg;
    }, fallback: null);
  }

  Future<List<TwilioMessage>> getMessages(
    String conversationSid, {
    int? count,
  }) async {
    return _runGuarded<List<TwilioMessage>>(
      'getMessages',
      () async {
        final list = await _client.getMessages(conversationSid, count: count);
        _messages
          ..clear()
          ..addAll(list);
        _lastStatusMessage = 'Loaded ${list.length} message(s)';
        _log('getMessages', 'conv=$conversationSid count=${list.length}');
        return list;
      },
      fallback: const [],
    );
  }

  void selectConversation(TwilioConversation conversation) {
    _selectedConversation = conversation;
    _participants.clear();
    _messages.clear();
    _typingIdentities.clear();
    notifyListeners();
  }

  void _handleEvent(TwilioConversationEvent event) {
    switch (event) {
      case ClientReadyEvent(:final status):
        _syncStatus = status;
        _isInitialized = true;
        _log('clientReady', 'status=${status.value}');
      case ClientConnectionStateChangedEvent(:final connectionState):
        _connectionState = connectionState;
        _log('clientConnectionStateChanged', 'state=${connectionState.value}');
      case ClientTokenAboutToExpireEvent():
        _log('clientTokenAboutToExpire', 'Access token expires soon');
      case ClientTokenExpiredEvent():
        _log('clientTokenExpired', 'Access token expired', isError: true);
      case ConversationAddedEvent(:final conversation):
        _upsertConversation(conversation);
        _log('conversationAdded', conversation.toString());
      case ConversationRemovedEvent(:final conversationSid):
        _conversations.removeWhere((c) => c.sid == conversationSid);
        if (_selectedConversation?.sid == conversationSid) {
          _selectedConversation = null;
        }
        _log('conversationRemoved', conversationSid);
      case ConversationUpdatedEvent(:final conversation, :final reason):
        _upsertConversation(conversation);
        _log('conversationUpdated', '${conversation.sid} reason=$reason');
      case ConversationJoinedEvent(:final conversation):
        _upsertConversation(conversation);
        _log('conversationJoined', conversation.toString());
      case ConversationLeftEvent(:final conversationSid):
        _log('conversationLeft', conversationSid);
      case ParticipantJoinedEvent(:final participant):
        if (_selectedConversation?.sid == participant.conversationSid) {
          _upsertParticipant(participant);
        }
        _log('participantJoined', participant.toString());
      case ParticipantLeftEvent(:final conversationSid, :final participantSid):
        if (_selectedConversation?.sid == conversationSid) {
          _participants.removeWhere((p) => p.sid == participantSid);
        }
        _log('participantLeft', '$conversationSid / $participantSid');
      case ParticipantUpdatedEvent(:final participant, :final reason):
        if (_selectedConversation?.sid == participant.conversationSid) {
          _upsertParticipant(participant);
        }
        _log('participantUpdated', '${participant.sid} reason=$reason');
      case MessageAddedEvent(:final message):
        if (_selectedConversation?.sid == message.conversationSid) {
          _upsertMessage(message);
        }
        _log('messageAdded', message.toString());
      case MessageRemovedEvent(:final conversationSid, :final messageSid):
        if (_selectedConversation?.sid == conversationSid) {
          _messages.removeWhere((m) => m.sid == messageSid);
        }
        _log('messageRemoved', '$conversationSid / $messageSid');
      case MessageUpdatedEvent(:final message, :final reason):
        if (_selectedConversation?.sid == message.conversationSid) {
          _upsertMessage(message);
        }
        _log('messageUpdated', '${message.sid} reason=$reason');
      case TypingStartedEvent(:final conversationSid, :final identity, :final participantSid):
        if (_selectedConversation?.sid == conversationSid) {
          _typingIdentities.add(identity ?? participantSid ?? 'someone');
        }
        _log('typingStarted', '$conversationSid / ${identity ?? participantSid}');
      case TypingEndedEvent(:final conversationSid, :final identity, :final participantSid):
        if (_selectedConversation?.sid == conversationSid) {
          _typingIdentities.remove(identity ?? participantSid ?? 'someone');
        }
        _log('typingEnded', '$conversationSid / ${identity ?? participantSid}');
      case UserUpdatedEvent(:final identity, :final friendlyName, :final reason):
        _log('userUpdated', '$identity ($friendlyName) reason=$reason');
      case TwilioErrorEvent(:final code, :final message, :final details):
        _setError('Error [$code]: $message ($details)');
      case UnknownEvent(:final eventType, :final data):
        _log('unknown:$eventType', '$data');
    }
    notifyListeners();
  }

  void _upsertConversation(TwilioConversation conv) {
    final idx = _conversations.indexWhere((c) => c.sid == conv.sid);
    if (idx == -1) {
      _conversations.add(conv);
    } else {
      _conversations[idx] = conv;
    }
    if (_selectedConversation?.sid == conv.sid) {
      _selectedConversation = conv;
    }
  }

  void _upsertParticipant(TwilioParticipant p) {
    final idx = _participants.indexWhere((e) => e.sid == p.sid);
    if (idx == -1) {
      _participants.add(p);
    } else {
      _participants[idx] = p;
    }
  }

  void _upsertMessage(TwilioMessage m) {
    final idx = _messages.indexWhere((e) => e.sid == m.sid);
    if (idx == -1) {
      _messages.add(m);
    } else {
      _messages[idx] = m;
    }
  }

  Future<T> _runGuarded<T>(
    String action,
    Future<T> Function() fn, {
    required T fallback,
  }) async {
    _isBusy = true;
    _lastError = null;
    notifyListeners();
    try {
      return await fn();
    } on TwilioConversationException catch (e) {
      _setError('$action [${e.code}]: ${e.message}');
      return fallback;
    } catch (e) {
      _setError('$action failed: $e');
      return fallback;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  void _setError(String message) {
    _lastError = message;
    _log('error', message, isError: true);
    notifyListeners();
  }

  void _log(String title, String detail, {bool isError = false}) {
    _logSink(
      EventLogEntry(
        timestamp: DateTime.now(),
        source: PluginSource.conversations,
        title: title,
        detail: detail,
        isError: isError,
      ),
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
