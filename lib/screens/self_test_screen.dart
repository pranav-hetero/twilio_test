import 'package:flutter/material.dart';

import '../services/plugin_self_test_runner.dart';
import '../services/twilio_credentials_controller.dart';

/// In-app automated test runner screen displaying pass/fail/skip verification
/// cards for `twilio_video`, `twilio_conversations_chat`, and JWT generation.
class SelfTestScreen extends StatelessWidget {
  final PluginSelfTestRunner runner;
  final TwilioCredentialsController credentialsController;

  const SelfTestScreen({
    super.key,
    required this.runner,
    required this.credentialsController,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([runner, credentialsController]),
      builder: (context, _) {
        final theme = Theme.of(context);
        final results = runner.results;

        return Column(
          children: [
            if (runner.isRunning) const LinearProgressIndicator(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Text(
                            'In-App Plugin Verification',
                            style: theme.textTheme.titleMedium,
                          ),
                          Wrap(
                            spacing: 6,
                            children: [
                              _SummaryChip(
                                label: 'Pass ${runner.passedCount}',
                                color: Colors.green,
                              ),
                              _SummaryChip(
                                label: 'Fail ${runner.failedCount}',
                                color: Colors.red,
                              ),
                              _SummaryChip(
                                label: 'Skip ${runner.skippedCount}',
                                color: Colors.orange,
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        key: const Key('self_test_live_e2e_switch'),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('Include live Twilio E2E checks'),
                        subtitle: Text(
                          credentialsController.hasChatCredentials
                              ? 'Video & Chat keys loaded (will connect & test live)'
                              : credentialsController.hasVideoCredentials
                              ? 'Video keys loaded; add Conversations Service SID for live Chat E2E'
                              : 'No Twilio keys loaded (live E2E checks will be skipped)',
                        ),
                        value: runner.includeLiveE2E,
                        onChanged:
                            runner.isRunning ? null : runner.setIncludeLiveE2E,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              key: const Key('self_test_run_btn'),
                              onPressed: runner.isRunning ? null : runner.runAll,
                              icon: Icon(
                                runner.isRunning
                                    ? Icons.hourglass_top
                                    : Icons.play_arrow,
                              ),
                              label: Text(
                                runner.isRunning
                                    ? 'Running Checks...'
                                    : 'Run All Checks',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            key: const Key('self_test_clear_btn'),
                            onPressed: runner.isRunning ? null : runner.reset,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Reset'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                itemCount: results.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = results[index];
                  return _SelfTestCard(item: item);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final Color color;

  const _SummaryChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _SelfTestCard extends StatelessWidget {
  final SelfTestCaseResult item;

  const _SelfTestCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, color, statusText) = switch (item.status) {
      SelfTestStatus.pending => (
        Icons.radio_button_unchecked,
        theme.colorScheme.outline,
        'PENDING',
      ),
      SelfTestStatus.running => (
        Icons.sync,
        theme.colorScheme.primary,
        'RUNNING',
      ),
      SelfTestStatus.passed => (Icons.check_circle, Colors.green, 'PASSED'),
      SelfTestStatus.failed => (Icons.error, theme.colorScheme.error, 'FAILED'),
      SelfTestStatus.skipped => (
        Icons.skip_next,
        Colors.orange,
        'SKIPPED',
      ),
    };

    return Card(
      key: Key('self_test_card_${item.id}'),
      child: ListTile(
        leading:
            item.status == SelfTestStatus.running
                ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
                : Icon(icon, color: color),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                item.category,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                item.title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.durationMs != null
                    ? '$statusText (${item.durationMs} ms)'
                    : statusText,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              if (item.detail != null && item.detail!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(item.detail!, style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
