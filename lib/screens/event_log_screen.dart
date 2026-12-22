import 'package:flutter/material.dart';

import '../models/event_log_entry.dart';

enum LogFilter { all, video, conversations, errors }

/// Unified real-time EventChannel & method call diagnostics inspector.
class EventLogScreen extends StatefulWidget {
  final List<EventLogEntry> entries;
  final VoidCallback onClear;

  const EventLogScreen({
    super.key,
    required this.entries,
    required this.onClear,
  });

  @override
  State<EventLogScreen> createState() => _EventLogScreenState();
}

class _EventLogScreenState extends State<EventLogScreen> {
  LogFilter _filter = LogFilter.all;

  @override
  Widget build(BuildContext context) {
    final filtered =
        widget.entries.where((entry) {
          switch (_filter) {
            case LogFilter.all:
              return true;
            case LogFilter.video:
              return entry.source == PluginSource.video;
            case LogFilter.conversations:
              return entry.source == PluginSource.conversations;
            case LogFilter.errors:
              return entry.isError;
          }
        }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<LogFilter>(
                    segments: const [
                      ButtonSegment(value: LogFilter.all, label: Text('All')),
                      ButtonSegment(
                        value: LogFilter.video,
                        label: Text('Video'),
                      ),
                      ButtonSegment(
                        value: LogFilter.conversations,
                        label: Text('Chat'),
                      ),
                      ButtonSegment(
                        value: LogFilter.errors,
                        label: Text('Errors'),
                      ),
                    ],
                    selected: {_filter},
                    onSelectionChanged:
                        (set) => setState(() => _filter = set.first),
                  ),
                ),
              ),
              IconButton(
                key: const Key('clear_logs_btn'),
                tooltip: 'Clear logs',
                onPressed: widget.onClear,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
        Expanded(
          child:
              filtered.isEmpty
                  ? const Center(child: Text('No events recorded yet'))
                  : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final e = filtered[index];
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          e.isError
                              ? Icons.error_outline
                              : (e.source == PluginSource.video
                                  ? Icons.videocam_outlined
                                  : Icons.chat_bubble_outline),
                          color:
                              e.isError
                                  ? Theme.of(context).colorScheme.error
                                  : Theme.of(context).colorScheme.primary,
                        ),
                        title: Text('[${e.formattedTime}] ${e.title}'),
                        subtitle: Text(e.detail),
                      );
                    },
                  ),
        ),
      ],
    );
  }
}
