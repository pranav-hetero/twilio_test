enum PluginSource { video, conversations }

/// Structured diagnostic entry for method invocations and EventChannel updates.
class EventLogEntry {
  final DateTime timestamp;
  final PluginSource source;
  final String title;
  final String detail;
  final bool isError;

  const EventLogEntry({
    required this.timestamp,
    required this.source,
    required this.title,
    required this.detail,
    this.isError = false,
  });

  String get formattedTime {
    final h = timestamp.hour.toString().padLeft(2, '0');
    final m = timestamp.minute.toString().padLeft(2, '0');
    final s = timestamp.second.toString().padLeft(2, '0');
    final ms = timestamp.millisecond.toString().padLeft(3, '0');
    return '$h:$m:$s.$ms';
  }
}
