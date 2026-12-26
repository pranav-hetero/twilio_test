import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:twilio_video/twilio_video.dart';

import '../models/event_log_entry.dart';

/// Callback used to push diagnostic log entries into the shared event log.
typedef LogSink = void Function(EventLogEntry entry);

/// Controller wrapping all [TwilioVideo] methods and [TwilioVideo.events].
class TwilioVideoController extends ChangeNotifier {
  final LogSink _logSink;
  StreamSubscription<TwilioEvent>? _subscription;

  bool _permissionsGranted = false;
  RoomInfo? _roomInfo;
  TwilioRoomState _roomState = TwilioRoomState.disconnected;
  bool _audioEnabled = true;
  bool _videoEnabled = true;
  bool _isFrontCamera = true;
  String? _dominantSpeakerSid;
  NetworkQualityLevel _localNetworkQuality = NetworkQualityLevel.unknown;
  final List<ParticipantInfo> _remoteParticipants = [];
  final List<DataTrackMessageEvent> _dataMessages = [];
  bool _isBusy = false;
  String? _lastError;
  String? _lastStatusMessage;
  bool _forceLocalPreview = false;

  TwilioVideoController({required LogSink onLog}) : _logSink = onLog {
    _subscription = TwilioVideo.events.listen(
      _handleEvent,
      onError: (Object error) {
        _setError('Event stream error: $error');
      },
    );
  }

  bool get permissionsGranted => _permissionsGranted;
  RoomInfo? get roomInfo => _roomInfo;
  TwilioRoomState get roomState => _roomState;
  bool get audioEnabled => _audioEnabled;
  bool get videoEnabled => _videoEnabled;
  bool get isFrontCamera => _isFrontCamera;
  String? get dominantSpeakerSid => _dominantSpeakerSid;
  NetworkQualityLevel get localNetworkQuality => _localNetworkQuality;
  List<ParticipantInfo> get remoteParticipants =>
      List.unmodifiable(_remoteParticipants);
  List<DataTrackMessageEvent> get dataMessages =>
      List.unmodifiable(_dataMessages);
  bool get isBusy => _isBusy;
  String? get lastError => _lastError;
  String? get lastStatusMessage => _lastStatusMessage;
  bool get forceLocalPreview => _forceLocalPreview;

  String? get localVideoTrackSid {
    final tracks = _roomInfo?.localParticipant.videoTracks;
    if (tracks == null || tracks.isEmpty) return null;
    return tracks.first.sid;
  }

  void setForceLocalPreview(bool value) {
    _forceLocalPreview = value;
    notifyListeners();
  }

  Future<bool> requestPermissions() async {
    return _runGuarded<bool>('requestPermissions', () async {
      final granted = await TwilioVideo.requestPermissions();
      _permissionsGranted = granted;
      _lastStatusMessage =
          granted ? 'Camera & microphone granted' : 'Permissions denied';
      _log('requestPermissions', 'granted=$granted', isError: !granted);
      return granted;
    }, fallback: false);
  }

  Future<RoomInfo?> connect({
    required String token,
    required String roomName,
    TwilioConnectOptions options = const TwilioConnectOptions(),
  }) async {
    if (token.trim().isEmpty || roomName.trim().isEmpty) {
      _setError('Token and room name are required');
      return null;
    }

    return _runGuarded<RoomInfo?>('connect', () async {
      if ((options.enableAudio || options.enableVideo) &&
          !_permissionsGranted) {
        final granted = await TwilioVideo.requestPermissions();
        _permissionsGranted = granted;
        _log('requestPermissions', 'auto granted=$granted', isError: !granted);
        if (!granted) {
          _lastError =
              'Camera & microphone permissions are required before connecting';
          _lastStatusMessage = 'Permissions denied';
          return null;
        }
      }

      _audioEnabled = options.enableAudio;
      _videoEnabled = options.enableVideo;
      final info = await TwilioVideo.connect(
        token: token.trim(),
        roomName: roomName.trim(),
        options: options,
      );
      _roomInfo = info;
      _roomState = info.state;
      _remoteParticipants
        ..clear()
        ..addAll(info.remoteParticipants);
      _lastStatusMessage = 'Connecting to ${info.name} (sid: ${info.sid})';
      _log('connect', 'room=${info.name} state=${info.state.name}');
      return info;
    }, fallback: null);
  }

  Future<void> disconnect() async {
    await _runGuarded<void>('disconnect', () async {
      await TwilioVideo.disconnect();
      _roomState = TwilioRoomState.disconnected;
      _remoteParticipants.clear();
      _dominantSpeakerSid = null;
      _lastStatusMessage = 'Disconnected';
      _log('disconnect', 'Requested room disconnect');
    }, fallback: null);
  }

  Future<void> setAudioEnabled(bool enabled) async {
    await _runGuarded<void>('setAudioEnabled', () async {
      await TwilioVideo.setAudioEnabled(enabled);
      _audioEnabled = enabled;
      _lastStatusMessage = 'Audio ${enabled ? 'enabled' : 'muted'}';
      _log('setAudioEnabled', 'enabled=$enabled');
    }, fallback: null);
  }

  Future<void> setVideoEnabled(bool enabled) async {
    await _runGuarded<void>('setVideoEnabled', () async {
      await TwilioVideo.setVideoEnabled(enabled);
      _videoEnabled = enabled;
      _lastStatusMessage = 'Video ${enabled ? 'enabled' : 'disabled'}';
      _log('setVideoEnabled', 'enabled=$enabled');
    }, fallback: null);
  }

  Future<bool> switchCamera() async {
    return _runGuarded<bool>('switchCamera', () async {
      final switched = await TwilioVideo.switchCamera();
      _lastStatusMessage =
          switched ? 'Camera switch requested' : 'Camera switch unavailable';
      _log('switchCamera', 'success=$switched', isError: !switched);
      return switched;
    }, fallback: false);
  }

  Future<void> publishData(String message) async {
    if (message.isEmpty) {
      _setError('Data message cannot be empty');
      return;
    }
    await _runGuarded<void>('publishData', () async {
      await TwilioVideo.publishData(message);
      _lastStatusMessage = 'Published data: $message';
      _log('publishData', 'message="$message"');
    }, fallback: null);
  }

  Future<void> disposePlugin() async {
    await _runGuarded<void>('dispose', () async {
      await TwilioVideo.dispose();
      _roomInfo = null;
      _roomState = TwilioRoomState.disconnected;
      _remoteParticipants.clear();
      _dominantSpeakerSid = null;
      _lastStatusMessage = 'Plugin media & room disposed';
      _log('dispose', 'Released native resources');
    }, fallback: null);
  }

  void _handleEvent(TwilioEvent event) {
    switch (event) {
      case RoomConnectingEvent(:final roomName):
        _roomState = TwilioRoomState.connecting;
        _log('roomConnecting', 'roomName=$roomName');
      case RoomConnectedEvent(:final roomInfo):
        _roomInfo = roomInfo;
        _roomState = roomInfo.state;
        _dominantSpeakerSid = roomInfo.dominantSpeakerSid;
        _remoteParticipants
          ..clear()
          ..addAll(roomInfo.remoteParticipants);
        _lastError = null;
        _lastStatusMessage = 'Connected to ${roomInfo.name}';
        _log(
          'roomConnected',
          'sid=${roomInfo.sid}, remote=${roomInfo.remoteParticipants.length}',
        );
      case RoomConnectFailedEvent(:final code, :final message):
        _roomState = TwilioRoomState.failed;
        _setError('Connect failed ($code): $message');
      case RoomReconnectingEvent(:final roomSid, :final message):
        _roomState = TwilioRoomState.reconnecting;
        _log('roomReconnecting', 'sid=$roomSid message=$message');
      case RoomReconnectedEvent(:final roomInfo):
        _roomInfo = roomInfo;
        _roomState = TwilioRoomState.reconnected;
        _log('roomReconnected', 'sid=${roomInfo.sid}');
      case RoomDisconnectedEvent(:final roomSid, :final code, :final message):
        _roomState = TwilioRoomState.disconnected;
        _remoteParticipants.clear();
        _dominantSpeakerSid = null;
        _lastStatusMessage = 'Room disconnected';
        _log(
          'roomDisconnected',
          'sid=$roomSid code=$code message=$message',
          isError: code != null && code != 0,
        );
      case ParticipantConnectedEvent(:final participant):
        _remoteParticipants.removeWhere((p) => p.sid == participant.sid);
        _remoteParticipants.add(participant);
        _log('participantConnected', '${participant.identity} (${participant.sid})');
      case ParticipantDisconnectedEvent(:final participantSid, :final identity):
        _remoteParticipants.removeWhere((p) => p.sid == participantSid);
        _log('participantDisconnected', '$identity ($participantSid)');
      case ParticipantReconnectingEvent(:final participantSid):
        _log('participantReconnecting', participantSid);
      case ParticipantReconnectedEvent(:final participantSid):
        _log('participantReconnected', participantSid);
      case TrackPublishedEvent(:final participantSid, :final publication):
        _log(
          'trackPublished',
          'participant=$participantSid track=${publication.sid} (${publication.trackType.name})',
        );
      case TrackUnpublishedEvent(:final participantSid, :final trackSid, :final trackType):
        _log(
          'trackUnpublished',
          'participant=$participantSid track=$trackSid ($trackType)',
        );
      case TrackSubscribedEvent(:final participantSid, :final publication):
        _upsertRemoteTrack(participantSid, publication);
        _log(
          'trackSubscribed',
          'participant=$participantSid track=${publication.sid} (${publication.trackType.name})',
        );
      case TrackUnsubscribedEvent(:final participantSid, :final trackSid, :final trackType):
        _removeRemoteTrack(participantSid, trackSid);
        _log(
          'trackUnsubscribed',
          'participant=$participantSid track=$trackSid ($trackType)',
        );
      case TrackSubscriptionFailedEvent(
        :final participantSid,
        :final trackSid,
        :final code,
        :final message,
      ):
        _setError(
          'Track subscribe failed ($code) p=$participantSid t=$trackSid: $message',
        );
      case TrackPublicationFailedEvent(
        :final participantSid,
        :final trackName,
        :final trackType,
        :final code,
        :final message,
      ):
        _setError(
          'Track publish failed ($code) p=$participantSid name=$trackName ($trackType): $message',
        );
      case TrackEnabledEvent(:final participantSid, :final trackSid):
        _log('trackEnabled', 'participant=$participantSid track=$trackSid');
      case TrackDisabledEvent(:final participantSid, :final trackSid):
        _log('trackDisabled', 'participant=$participantSid track=$trackSid');
      case DataTrackMessageEvent():
        _dataMessages.insert(0, event);
        _log(
          'dataTrackMessage',
          'from=${event.participantSid} track=${event.trackSid}: ${event.message}',
        );
      case DominantSpeakerChangedEvent(:final participantSid):
        _dominantSpeakerSid = participantSid;
        _log('dominantSpeakerChanged', 'sid=$participantSid');
      case NetworkQualityChangedEvent(:final participantSid, :final level):
        if (participantSid == _roomInfo?.localParticipant.sid) {
          _localNetworkQuality = level;
        }
        _log('networkQualityChanged', 'p=$participantSid level=${level.name}');
      case CameraSwitchedEvent(:final isFrontCamera):
        _isFrontCamera = isFrontCamera;
        _log('cameraSwitched', 'isFrontCamera=$isFrontCamera');
      case TwilioErrorEvent(:final code, :final message, :final platformCode):
        _setError('Error $code ($platformCode): $message');
      case UnknownTwilioEvent(:final eventType, :final data):
        _log('unknown:$eventType', '$data');
    }
    notifyListeners();
  }

  void _upsertRemoteTrack(String participantSid, TrackPublication pub) {
    final idx = _remoteParticipants.indexWhere((p) => p.sid == participantSid);
    if (idx == -1) return;
    final current = _remoteParticipants[idx];
    final audio = List<TrackPublication>.from(current.audioTracks);
    final video = List<TrackPublication>.from(current.videoTracks);
    final data = List<TrackPublication>.from(current.dataTracks);
    switch (pub.trackType) {
      case TwilioTrackType.audio:
        audio.removeWhere((t) => t.sid == pub.sid);
        audio.add(pub);
      case TwilioTrackType.video:
        video.removeWhere((t) => t.sid == pub.sid);
        video.add(pub);
      case TwilioTrackType.data:
        data.removeWhere((t) => t.sid == pub.sid);
        data.add(pub);
    }
    _remoteParticipants[idx] = ParticipantInfo(
      sid: current.sid,
      identity: current.identity,
      isLocal: current.isLocal,
      networkQualityLevel: current.networkQualityLevel,
      audioTracks: audio,
      videoTracks: video,
      dataTracks: data,
    );
  }

  void _removeRemoteTrack(String participantSid, String trackSid) {
    final idx = _remoteParticipants.indexWhere((p) => p.sid == participantSid);
    if (idx == -1) return;
    final current = _remoteParticipants[idx];
    _remoteParticipants[idx] = ParticipantInfo(
      sid: current.sid,
      identity: current.identity,
      isLocal: current.isLocal,
      networkQualityLevel: current.networkQualityLevel,
      audioTracks:
          current.audioTracks.where((t) => t.sid != trackSid).toList(),
      videoTracks:
          current.videoTracks.where((t) => t.sid != trackSid).toList(),
      dataTracks: current.dataTracks.where((t) => t.sid != trackSid).toList(),
    );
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
    } on PlatformException catch (e) {
      _setError('$action failed [${e.code}]: ${e.message}');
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
        source: PluginSource.video,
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
