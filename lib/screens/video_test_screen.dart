import 'package:flutter/material.dart';
import 'package:twilio_video/twilio_video.dart';

import '../services/twilio_credentials_controller.dart';
import '../services/twilio_video_controller.dart';

const _defaultVideoToken = String.fromEnvironment('TWILIO_VIDEO_TOKEN');
const _defaultRoomName = String.fromEnvironment(
  'TWILIO_ROOM_NAME',
  defaultValue: 'ios-test-room',
);

/// Interactive test lab for all [TwilioVideo] methods, events, and [TwilioVideoView].
class VideoTestScreen extends StatefulWidget {
  final TwilioVideoController controller;
  final TwilioCredentialsController? credentialsController;

  const VideoTestScreen({
    super.key,
    required this.controller,
    this.credentialsController,
  });

  @override
  State<VideoTestScreen> createState() => _VideoTestScreenState();
}

class _VideoTestScreenState extends State<VideoTestScreen> {
  final _tokenController = TextEditingController(text: _defaultVideoToken);
  final _roomController = TextEditingController(text: _defaultRoomName);
  final _dataController = TextEditingController(text: 'hello-from-flutter');

  bool _enableAudio = true;
  bool _enableVideo = true;
  bool _enableDataTracks = true;
  bool _enableDominantSpeaker = true;
  bool _enableNetworkQuality = true;
  String _scaleType = 'fill';

  @override
  void dispose() {
    _tokenController.dispose();
    _roomController.dispose();
    _dataController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final room = ctrl.roomInfo;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _StatusCard(controller: ctrl),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Room Connection',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('video_room_input'),
                      controller: _roomController,
                      decoration: const InputDecoration(
                        labelText: 'Room Name',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('video_token_input'),
                      controller: _tokenController,
                      decoration: InputDecoration(
                        labelText: 'Twilio Video Access Token (JWT)',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon:
                            widget.credentialsController == null
                                ? null
                                : IconButton(
                                  key: const Key('video_generate_token_btn'),
                                  tooltip: 'Generate JWT from Keys tab',
                                  icon: const Icon(Icons.key),
                                  onPressed: () {
                                    final token = widget.credentialsController!
                                        .generateVideoToken(
                                          roomName: _roomController.text,
                                        );
                                    if (token != null) {
                                      _tokenController.text = token;
                                    } else if (widget
                                            .credentialsController!
                                            .lastError !=
                                        null) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            widget
                                                .credentialsController!
                                                .lastError!,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                ),
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        FilterChip(
                          label: const Text('Audio'),
                          selected: _enableAudio,
                          onSelected: (v) => setState(() => _enableAudio = v),
                        ),
                        FilterChip(
                          label: const Text('Video'),
                          selected: _enableVideo,
                          onSelected: (v) => setState(() => _enableVideo = v),
                        ),
                        FilterChip(
                          label: const Text('DataTrack'),
                          selected: _enableDataTracks,
                          onSelected:
                              (v) => setState(() => _enableDataTracks = v),
                        ),
                        FilterChip(
                          label: const Text('DominantSpeaker'),
                          selected: _enableDominantSpeaker,
                          onSelected:
                              (v) => setState(() => _enableDominantSpeaker = v),
                        ),
                        FilterChip(
                          label: const Text('NetQuality'),
                          selected: _enableNetworkQuality,
                          onSelected:
                              (v) => setState(() => _enableNetworkQuality = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('video_permissions_btn'),
                          onPressed:
                              ctrl.isBusy ? null : ctrl.requestPermissions,
                          icon: const Icon(Icons.verified_user_outlined),
                          label: const Text('Permissions'),
                        ),
                        FilledButton.icon(
                          key: const Key('video_connect_btn'),
                          onPressed:
                              ctrl.isBusy
                                  ? null
                                  : () {
                                    var token = _tokenController.text.trim();
                                    if (token.isEmpty &&
                                        widget.credentialsController
                                                ?.hasVideoCredentials ==
                                            true) {
                                      final generated = widget
                                          .credentialsController!
                                          .generateVideoToken(
                                            roomName: _roomController.text,
                                          );
                                      if (generated != null) {
                                        token = generated;
                                        _tokenController.text = generated;
                                      }
                                    }
                                    ctrl.connect(
                                      token: token,
                                      roomName: _roomController.text,
                                      options: TwilioConnectOptions(
                                        enableAudio: _enableAudio,
                                        enableVideo: _enableVideo,
                                        enableDataTracks: _enableDataTracks,
                                        enableDominantSpeaker:
                                            _enableDominantSpeaker,
                                        enableNetworkQuality:
                                            _enableNetworkQuality,
                                      ),
                                    );
                                  },
                          icon: const Icon(Icons.videocam),
                          label: const Text('Connect'),
                        ),
                        OutlinedButton.icon(
                          key: const Key('video_disconnect_btn'),
                          onPressed: ctrl.isBusy ? null : ctrl.disconnect,
                          icon: const Icon(Icons.call_end),
                          label: const Text('Disconnect'),
                        ),
                        OutlinedButton.icon(
                          key: const Key('video_dispose_btn'),
                          onPressed: ctrl.isBusy ? null : ctrl.disposePlugin,
                          icon: const Icon(Icons.cleaning_services_outlined),
                          label: const Text('Dispose'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Media & Data Controls',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          key: const Key('video_toggle_audio_btn'),
                          onPressed:
                              () => ctrl.setAudioEnabled(!ctrl.audioEnabled),
                          icon: Icon(
                            ctrl.audioEnabled ? Icons.mic : Icons.mic_off,
                          ),
                          label: Text(
                            ctrl.audioEnabled ? 'Mute Audio' : 'Unmute Audio',
                          ),
                        ),
                        FilledButton.tonalIcon(
                          key: const Key('video_toggle_video_btn'),
                          onPressed:
                              () => ctrl.setVideoEnabled(!ctrl.videoEnabled),
                          icon: Icon(
                            ctrl.videoEnabled
                                ? Icons.videocam
                                : Icons.videocam_off,
                          ),
                          label: Text(
                            ctrl.videoEnabled ? 'Pause Video' : 'Resume Video',
                          ),
                        ),
                        FilledButton.tonalIcon(
                          key: const Key('video_switch_camera_btn'),
                          onPressed: ctrl.switchCamera,
                          icon: const Icon(Icons.cameraswitch),
                          label: Text(
                            ctrl.isFrontCamera
                                ? 'Switch (Front)'
                                : 'Switch (Back)',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('video_data_input'),
                            controller: _dataController,
                            decoration: const InputDecoration(
                              labelText: 'Data Track Message',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const Key('video_publish_data_btn'),
                          onPressed:
                              () => ctrl.publishData(_dataController.text),
                          child: const Text('Publish'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Video Renderers (UiKitView on iOS)',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'fill', label: Text('Fill')),
                            ButtonSegment(value: 'fit', label: Text('Fit')),
                          ],
                          selected: {_scaleType},
                          onSelectionChanged:
                              (set) => setState(() => _scaleType = set.first),
                        ),
                        const SizedBox(width: 8),
                        Switch(
                          key: const Key('video_force_preview_switch'),
                          value: ctrl.forceLocalPreview,
                          onChanged: ctrl.setForceLocalPreview,
                        ),
                      ],
                    ),
                    const Text(
                      'Local view keys on trackSid because iOS TwilioVideoPlatformView binds in init.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                    const SizedBox(height: 8),
                    if ((ctrl.roomState == TwilioRoomState.connected ||
                            ctrl.roomState == TwilioRoomState.reconnected ||
                            ctrl.forceLocalPreview) &&
                        ctrl.videoEnabled)
                      SizedBox(
                        height: 180,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: TwilioVideoView(
                            key: ValueKey(
                              'local_${room?.sid ?? 'preview'}_${ctrl.localVideoTrackSid ?? 'none'}_${ctrl.isFrontCamera}_$_scaleType',
                            ),
                            isLocal: true,
                            mirror: ctrl.isFrontCamera,
                            scaleType: _scaleType,
                          ),
                        ),
                      )
                    else
                      Container(
                        height: 100,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.black12,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Connect with Video or toggle Preview to mount TwilioVideoView',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    if (ctrl.remoteParticipants.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Remote Participants (${ctrl.remoteParticipants.length})',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      ...ctrl.remoteParticipants.map((participant) {
                        final trackSid =
                            participant.videoTracks.isNotEmpty
                                ? participant.videoTracks.first.sid
                                : null;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color:
                                  ctrl.dominantSpeakerSid == participant.sid
                                      ? Theme.of(context).colorScheme.primary
                                      : Colors.black26,
                              width:
                                  ctrl.dominantSpeakerSid == participant.sid
                                      ? 2
                                      : 1,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${participant.identity} (${participant.sid}) • NQ: ${participant.networkQualityLevel.name}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (trackSid != null) ...[
                                const SizedBox(height: 6),
                                SizedBox(
                                  height: 160,
                                  child: TwilioVideoView(
                                    key: ValueKey('remote_$trackSid'),
                                    trackSid: trackSid,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
            if (ctrl.dataMessages.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Received Data Track Messages',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      ...ctrl.dataMessages
                          .take(10)
                          .map(
                            (m) => Text(
                              '• [${m.trackSid}] ${m.message}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatusCard extends StatelessWidget {
  final TwilioVideoController controller;

  const _StatusCard({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(label: Text('State: ${controller.roomState.name}')),
                Chip(
                  label: Text(
                    'Perms: ${controller.permissionsGranted ? 'Granted' : 'Unchecked/Denied'}',
                  ),
                ),
                Chip(
                  label: Text(
                    'NetQuality: ${controller.localNetworkQuality.name}',
                  ),
                ),
              ],
            ),
            if (controller.lastStatusMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  controller.lastStatusMessage!,
                  key: const Key('video_status_text'),
                ),
              ),
            if (controller.lastError != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  controller.lastError!,
                  key: const Key('video_error_text'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
