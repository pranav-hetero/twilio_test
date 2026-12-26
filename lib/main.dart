import 'package:flutter/material.dart';

import 'models/event_log_entry.dart';
import 'screens/conversations_test_screen.dart';
import 'screens/credentials_screen.dart';
import 'screens/event_log_screen.dart';
import 'screens/self_test_screen.dart';
import 'screens/video_test_screen.dart';
import 'services/plugin_self_test_runner.dart';
import 'services/twilio_chat_controller.dart';
import 'services/twilio_credentials_controller.dart';
import 'services/twilio_video_controller.dart';

void main() {
  runApp(const TwilioTestApp());
}

/// Test harness application for verifying `twilio_video` and
/// `twilio_conversations_chat` on iOS and cross-platform Flutter.
class TwilioTestApp extends StatefulWidget {
  final bool autoLoadEnvAsset;

  const TwilioTestApp({super.key, this.autoLoadEnvAsset = true});

  @override
  State<TwilioTestApp> createState() => _TwilioTestAppState();
}

class _TwilioTestAppState extends State<TwilioTestApp> {
  final List<EventLogEntry> _logs = [];
  late final TwilioCredentialsController _credentialsController;
  late final TwilioVideoController _videoController;
  late final TwilioChatController _chatController;
  late final PluginSelfTestRunner _selfTestRunner;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _credentialsController = TwilioCredentialsController();
    if (widget.autoLoadEnvAsset) {
      _credentialsController.loadFromEnvAsset();
    }
    _videoController = TwilioVideoController(onLog: _addLog);
    _chatController = TwilioChatController(onLog: _addLog);
    _selfTestRunner = PluginSelfTestRunner(
      credentialsController: _credentialsController,
      onLog: _addLog,
    );
  }

  void _addLog(EventLogEntry entry) {
    if (!mounted) {
      _logs.insert(0, entry);
      return;
    }
    setState(() {
      _logs.insert(0, entry);
      if (_logs.length > 300) {
        _logs.removeLast();
      }
    });
  }

  void _clearLogs() {
    setState(() => _logs.clear());
  }

  @override
  void dispose() {
    _selfTestRunner.dispose();
    _credentialsController.dispose();
    _videoController.dispose();
    _chatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Twilio Plugins iOS Test Harness',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFF22F46),
        useMaterial3: true,
      ),
      home: Scaffold(
        appBar: AppBar(title: const Text('Twilio iOS Plugin Verifier')),
        body: IndexedStack(
          index: _currentIndex,
          children: [
            VideoTestScreen(
              controller: _videoController,
              credentialsController: _credentialsController,
            ),
            ConversationsTestScreen(
              controller: _chatController,
              credentialsController: _credentialsController,
            ),
            CredentialsScreen(controller: _credentialsController),
            SelfTestScreen(
              runner: _selfTestRunner,
              credentialsController: _credentialsController,
            ),
            EventLogScreen(entries: _logs, onClear: _clearLogs),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
          destinations: [
            const NavigationDestination(
              key: Key('nav_video_tab'),
              icon: Icon(Icons.videocam_outlined),
              selectedIcon: Icon(Icons.videocam),
              label: 'Video',
            ),
            const NavigationDestination(
              key: Key('nav_chat_tab'),
              icon: Icon(Icons.chat_outlined),
              selectedIcon: Icon(Icons.chat),
              label: 'Chat',
            ),
            const NavigationDestination(
              key: Key('nav_creds_tab'),
              icon: Icon(Icons.key_outlined),
              selectedIcon: Icon(Icons.key),
              label: 'Keys',
            ),
            const NavigationDestination(
              key: Key('nav_tests_tab'),
              icon: Icon(Icons.science_outlined),
              selectedIcon: Icon(Icons.science),
              label: 'Tests',
            ),
            NavigationDestination(
              key: const Key('nav_events_tab'),
              icon: Badge.count(
                count: _logs.length,
                isLabelVisible: _logs.isNotEmpty,
                child: const Icon(Icons.list_alt_outlined),
              ),
              label: 'Events',
            ),
          ],
        ),
      ),
    );
  }
}
