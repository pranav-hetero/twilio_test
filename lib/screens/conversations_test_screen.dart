import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/twilio_chat_controller.dart';
import '../services/twilio_credentials_controller.dart';

const _defaultChatToken = String.fromEnvironment('TWILIO_CHAT_TOKEN');

/// Interactive test lab for all 14 [TwilioConversations] methods and events.
class ConversationsTestScreen extends StatefulWidget {
  final TwilioChatController controller;
  final TwilioCredentialsController? credentialsController;

  const ConversationsTestScreen({
    super.key,
    required this.controller,
    this.credentialsController,
  });

  @override
  State<ConversationsTestScreen> createState() =>
      _ConversationsTestScreenState();
}

class _ConversationsTestScreenState extends State<ConversationsTestScreen> {
  final _tokenController = TextEditingController(text: _defaultChatToken);
  final _friendlyNameController = TextEditingController(text: 'iOS Test Chat');
  final _uniqueNameController = TextEditingController();
  final _lookupSidController = TextEditingController();
  final _attributesController = TextEditingController(text: '{"env":"ios"}');
  final _participantController = TextEditingController();
  final _messageController = TextEditingController();
  final _messageCountController = TextEditingController(text: '50');

  @override
  void dispose() {
    _tokenController.dispose();
    _friendlyNameController.dispose();
    _uniqueNameController.dispose();
    _lookupSidController.dispose();
    _attributesController.dispose();
    _participantController.dispose();
    _messageController.dispose();
    _messageCountController.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _parseAttributes() {
    final raw = _attributesController.text.trim();
    if (raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      return {'raw': raw};
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final selected = ctrl.selectedConversation;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _ChatStatusCard(controller: ctrl),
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
                      'Client Lifecycle',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('chat_token_input'),
                      controller: _tokenController,
                      decoration: InputDecoration(
                        labelText: 'Conversations Access Token (JWT)',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon:
                            widget.credentialsController == null
                                ? null
                                : IconButton(
                                  key: const Key('chat_generate_token_btn'),
                                  tooltip: 'Generate JWT from Keys tab',
                                  icon: const Icon(Icons.key),
                                  onPressed: () {
                                    final token =
                                        widget.credentialsController!
                                            .generateChatToken();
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
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          key: const Key('chat_platform_version_btn'),
                          onPressed:
                              ctrl.isBusy ? null : ctrl.fetchPlatformVersion,
                          child: const Text('Platform Version'),
                        ),
                        FilledButton(
                          key: const Key('chat_initialize_btn'),
                          onPressed:
                              ctrl.isBusy
                                  ? null
                                  : () {
                                    var token = _tokenController.text.trim();
                                    if (token.isEmpty &&
                                        widget.credentialsController
                                                ?.hasChatCredentials ==
                                            true) {
                                      final generated =
                                          widget.credentialsController!
                                              .generateChatToken();
                                      if (generated != null) {
                                        token = generated;
                                        _tokenController.text = generated;
                                      }
                                    }
                                    ctrl.initialize(token);
                                  },
                          child: const Text('Initialize'),
                        ),
                        OutlinedButton(
                          key: const Key('chat_update_token_btn'),
                          onPressed:
                              ctrl.isBusy
                                  ? null
                                  : () {
                                    var token = _tokenController.text.trim();
                                    if (widget.credentialsController
                                            ?.hasChatCredentials ==
                                        true) {
                                      final generated =
                                          widget.credentialsController!
                                              .generateChatToken();
                                      if (generated != null && token.isEmpty) {
                                        token = generated;
                                        _tokenController.text = generated;
                                      }
                                    }
                                    ctrl.updateToken(token);
                                  },
                          child: const Text('Update Token'),
                        ),
                        OutlinedButton(
                          key: const Key('chat_shutdown_btn'),
                          onPressed: ctrl.isBusy ? null : ctrl.shutdown,
                          child: const Text('Shutdown'),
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
                      'Conversations',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('chat_friendly_name_input'),
                      controller: _friendlyNameController,
                      decoration: const InputDecoration(
                        labelText: 'Friendly Name',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('chat_unique_name_input'),
                            controller: _uniqueNameController,
                            decoration: const InputDecoration(
                              labelText: 'Unique Name (optional)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            key: const Key('chat_attributes_input'),
                            controller: _attributesController,
                            decoration: const InputDecoration(
                              labelText: 'Attributes JSON',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton(
                          key: const Key('chat_create_conv_btn'),
                          onPressed:
                              ctrl.isBusy
                                  ? null
                                  : () => ctrl.createConversation(
                                    friendlyName: _friendlyNameController.text,
                                    uniqueName: _uniqueNameController.text,
                                    attributes: _parseAttributes(),
                                  ),
                          child: const Text('Create'),
                        ),
                        OutlinedButton(
                          key: const Key('chat_list_convs_btn'),
                          onPressed:
                              ctrl.isBusy ? null : ctrl.getMyConversations,
                          child: const Text('Get My Conversations'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('chat_lookup_sid_input'),
                      controller: _lookupSidController,
                      decoration: const InputDecoration(
                        labelText: 'Conversation SID or Unique Name',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          key: const Key('chat_get_conv_btn'),
                          onPressed:
                              ctrl.isBusy
                                  ? null
                                  : () => ctrl.getConversation(
                                    _lookupSidController.text.trim(),
                                  ),
                          child: const Text('Fetch'),
                        ),
                        OutlinedButton(
                          key: const Key('chat_join_conv_btn'),
                          onPressed:
                              ctrl.isBusy
                                  ? null
                                  : () => ctrl.joinConversation(
                                    _lookupSidController.text.trim(),
                                  ),
                          child: const Text('Join'),
                        ),
                        OutlinedButton(
                          key: const Key('chat_leave_conv_btn'),
                          onPressed:
                              ctrl.isBusy
                                  ? null
                                  : () => ctrl.leaveConversation(
                                    _lookupSidController.text.trim(),
                                  ),
                          child: const Text('Leave'),
                        ),
                      ],
                    ),
                    if (ctrl.conversations.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      ...ctrl.conversations.map((conv) {
                        final isSelected = selected?.sid == conv.sid;
                        return ListTile(
                          dense: true,
                          selected: isSelected,
                          title: Text(conv.friendlyName ?? conv.sid),
                          subtitle: Text(
                            '${conv.sid} • ${conv.status.value}',
                          ),
                          onTap: () => ctrl.selectConversation(conv),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              TextButton(
                                onPressed:
                                    () => ctrl.joinConversation(conv.sid),
                                child: const Text('Join'),
                              ),
                              TextButton(
                                onPressed:
                                    () => ctrl.leaveConversation(conv.sid),
                                child: const Text('Leave'),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (selected != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Participants (${selected.friendlyName ?? selected.sid})',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('chat_participant_input'),
                              controller: _participantController,
                              decoration: const InputDecoration(
                                labelText: 'Identity',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            key: const Key('chat_add_participant_btn'),
                            onPressed:
                                ctrl.isBusy
                                    ? null
                                    : () => ctrl.addParticipant(
                                      selected.sid,
                                      _participantController.text.trim(),
                                    ),
                            child: const Text('Add'),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton(
                            key: const Key('chat_get_participants_btn'),
                            onPressed:
                                ctrl.isBusy
                                    ? null
                                    : () => ctrl.getParticipants(selected.sid),
                            child: const Text('Refresh'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ...ctrl.participants.map(
                        (p) => ListTile(
                          dense: true,
                          title: Text(p.identity ?? p.sid),
                          subtitle: Text(p.sid),
                          trailing: IconButton(
                            icon: const Icon(Icons.person_remove_outlined),
                            onPressed:
                                () =>
                                    ctrl.removeParticipant(selected.sid, p.sid),
                          ),
                        ),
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
                              'Messages',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          SizedBox(
                            width: 72,
                            child: TextField(
                              key: const Key('chat_message_count_input'),
                              controller: _messageCountController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Count',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            key: const Key('chat_get_messages_btn'),
                            onPressed:
                                ctrl.isBusy
                                    ? null
                                    : () => ctrl.getMessages(
                                      selected.sid,
                                      count: int.tryParse(
                                        _messageCountController.text.trim(),
                                      ),
                                    ),
                            child: const Text('Fetch Messages'),
                          ),
                        ],
                      ),
                      if (ctrl.typingIdentities.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Typing: ${ctrl.typingIdentities.join(', ')}',
                            style: const TextStyle(
                              fontStyle: FontStyle.italic,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('chat_message_input'),
                              controller: _messageController,
                              decoration: const InputDecoration(
                                labelText: 'Message Body',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            key: const Key('chat_send_message_btn'),
                            onPressed:
                                ctrl.isBusy
                                    ? null
                                    : () async {
                                      final body = _messageController.text;
                                      if (body.isEmpty) return;
                                      await ctrl.sendMessage(
                                        selected.sid,
                                        body,
                                      );
                                      _messageController.clear();
                                    },
                            child: const Text('Send'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...ctrl.messages.map(
                        (m) => ListTile(
                          dense: true,
                          title: Text(m.body ?? '(no body)'),
                          subtitle: Text(
                            '${m.author ?? 'unknown'} • #${m.messageIndex} • ${m.sid}',
                          ),
                          trailing:
                              m.hasMedia ? const Icon(Icons.attachment) : null,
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

class _ChatStatusCard extends StatelessWidget {
  final TwilioChatController controller;

  const _ChatStatusCard({required this.controller});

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
                Chip(
                  label: Text(
                    'Platform: ${controller.platformVersion ?? 'unchecked'}',
                  ),
                ),
                Chip(label: Text('Sync: ${controller.syncStatus.value}')),
                Chip(label: Text('Conn: ${controller.connectionState.value}')),
              ],
            ),
            if (controller.lastStatusMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  controller.lastStatusMessage!,
                  key: const Key('chat_status_text'),
                ),
              ),
            if (controller.lastError != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  controller.lastError!,
                  key: const Key('chat_error_text'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
