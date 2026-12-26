import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/twilio_credentials_controller.dart';

/// Screen for entering Twilio API credentials and minting Video / Conversations
/// Access Token JWTs locally for QA testing.
class CredentialsScreen extends StatefulWidget {
  final TwilioCredentialsController controller;

  const CredentialsScreen({super.key, required this.controller});

  @override
  State<CredentialsScreen> createState() => _CredentialsScreenState();
}

class _CredentialsScreenState extends State<CredentialsScreen> {
  late final TextEditingController _accountSidCtrl;
  late final TextEditingController _apiKeySidCtrl;
  late final TextEditingController _apiKeySecretCtrl;
  late final TextEditingController _serviceSidCtrl;
  late final TextEditingController _identityCtrl;
  late final TextEditingController _roomCtrl;
  late final TextEditingController _ttlCtrl;
  bool _obscureSecret = true;

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    _accountSidCtrl = TextEditingController(text: c.accountSid);
    _apiKeySidCtrl = TextEditingController(text: c.apiKeySid);
    _apiKeySecretCtrl = TextEditingController(text: c.apiKeySecret);
    _serviceSidCtrl = TextEditingController(text: c.chatServiceSid);
    _identityCtrl = TextEditingController(text: c.identity);
    _roomCtrl = TextEditingController(text: c.defaultRoomName);
    _ttlCtrl = TextEditingController(text: c.ttlSeconds.toString());
    c.addListener(_syncFromController);
  }

  void _syncFromController() {
    final c = widget.controller;
    if (_accountSidCtrl.text.isEmpty && c.accountSid.isNotEmpty) {
      _accountSidCtrl.text = c.accountSid;
    }
    if (_apiKeySidCtrl.text.isEmpty && c.apiKeySid.isNotEmpty) {
      _apiKeySidCtrl.text = c.apiKeySid;
    }
    if (_apiKeySecretCtrl.text.isEmpty && c.apiKeySecret.isNotEmpty) {
      _apiKeySecretCtrl.text = c.apiKeySecret;
    }
    if (_serviceSidCtrl.text.isEmpty && c.chatServiceSid.isNotEmpty) {
      _serviceSidCtrl.text = c.chatServiceSid;
    }
    if (_identityCtrl.text == 'ios-tester' && c.identity != 'ios-tester') {
      _identityCtrl.text = c.identity;
    }
    if (_roomCtrl.text == 'ios-test-room' &&
        c.defaultRoomName != 'ios-test-room') {
      _roomCtrl.text = c.defaultRoomName;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncFromController);
    _accountSidCtrl.dispose();
    _apiKeySidCtrl.dispose();
    _apiKeySecretCtrl.dispose();
    _serviceSidCtrl.dispose();
    _identityCtrl.dispose();
    _roomCtrl.dispose();
    _ttlCtrl.dispose();
    super.dispose();
  }

  void _syncToController() {
    widget.controller.updateCredentials(
      accountSid: _accountSidCtrl.text,
      apiKeySid: _apiKeySidCtrl.text,
      apiKeySecret: _apiKeySecretCtrl.text,
      chatServiceSid: _serviceSidCtrl.text,
      identity: _identityCtrl.text,
      ttlSeconds: int.tryParse(_ttlCtrl.text.trim()) ?? 3600,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Test Harness Only: Enter your Twilio Account SID, API Key SID, '
                  'API Key Secret, and Conversations Service SID (or pass via '
                  '--dart-define-from-file=env.json) to mint HS256 Access Token JWTs '
                  'inside the app.',
                  style: TextStyle(fontSize: 12),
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
                      'Twilio Credentials',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('creds_account_sid_input'),
                      controller: _accountSidCtrl,
                      onChanged: (_) => _syncToController(),
                      decoration: const InputDecoration(
                        labelText: 'Account SID (AC...)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('creds_api_key_sid_input'),
                      controller: _apiKeySidCtrl,
                      onChanged: (_) => _syncToController(),
                      decoration: const InputDecoration(
                        labelText: 'API Key SID (SK...)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('creds_api_secret_input'),
                      controller: _apiKeySecretCtrl,
                      obscureText: _obscureSecret,
                      onChanged: (_) => _syncToController(),
                      decoration: InputDecoration(
                        labelText: 'API Key Secret',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon: IconButton(
                          onPressed:
                              () => setState(
                                () => _obscureSecret = !_obscureSecret,
                              ),
                          icon: Icon(
                            _obscureSecret
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('creds_service_sid_input'),
                      controller: _serviceSidCtrl,
                      onChanged: (_) => _syncToController(),
                      decoration: const InputDecoration(
                        labelText: 'Conversations Service SID (IS...)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            key: const Key('creds_identity_input'),
                            controller: _identityCtrl,
                            onChanged: (_) => _syncToController(),
                            decoration: const InputDecoration(
                              labelText: 'Identity',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            key: const Key('creds_ttl_input'),
                            controller: _ttlCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => _syncToController(),
                            decoration: const InputDecoration(
                              labelText: 'TTL (s)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('creds_room_input'),
                      controller: _roomCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Video Room Scope (optional)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    if (ctrl.lastError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          ctrl.lastError!,
                          key: const Key('creds_error_text'),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          key: const Key('creds_gen_video_btn'),
                          onPressed: () {
                            _syncToController();
                            ctrl.generateVideoToken(roomName: _roomCtrl.text);
                          },
                          icon: const Icon(Icons.videocam),
                          label: const Text('Generate Video Token'),
                        ),
                        FilledButton.tonalIcon(
                          key: const Key('creds_gen_chat_btn'),
                          onPressed: () {
                            _syncToController();
                            ctrl.generateChatToken();
                          },
                          icon: const Icon(Icons.chat),
                          label: const Text('Generate Chat Token'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (ctrl.lastGeneratedVideoToken != null) ...[
              const SizedBox(height: 12),
              _TokenPreviewCard(
                title: 'Generated Video JWT',
                tokenKey: const Key('creds_video_jwt_text'),
                token: ctrl.lastGeneratedVideoToken!,
              ),
            ],
            if (ctrl.lastGeneratedChatToken != null) ...[
              const SizedBox(height: 12),
              _TokenPreviewCard(
                title: 'Generated Conversations JWT',
                tokenKey: const Key('creds_chat_jwt_text'),
                token: ctrl.lastGeneratedChatToken!,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _TokenPreviewCard extends StatelessWidget {
  final String title;
  final Key tokenKey;
  final String token;

  const _TokenPreviewCard({
    required this.title,
    required this.tokenKey,
    required this.token,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Copy JWT',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: token));
                  },
                  icon: const Icon(Icons.copy, size: 18),
                ),
              ],
            ),
            SelectableText(
              token,
              key: tokenKey,
              maxLines: 3,
              style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
            ),
          ],
        ),
      ),
    );
  }
}
