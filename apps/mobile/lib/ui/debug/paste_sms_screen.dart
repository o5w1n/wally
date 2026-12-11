import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/tables.dart';
import '../../ingest/ingestion_pipeline.dart';
import '../../providers/app_providers.dart';

/// Debug-only screen to paste and ingest an MTN MoMo SMS directly into the pipeline.
class PasteSmsScreen extends ConsumerStatefulWidget {
  const PasteSmsScreen({super.key});

  @override
  ConsumerState<PasteSmsScreen> createState() => _PasteSmsScreenState();
}

class _PasteSmsScreenState extends ConsumerState<PasteSmsScreen> {
  final _senderController = TextEditingController(text: 'MobileMoney');
  final _bodyController = TextEditingController();

  bool _submitting = false;
  IngestOutcome? _lastOutcome;
  String? _errorMessage;

  @override
  void dispose() {
    _senderController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _onIngestPressed() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final outcome = await ref.read(ingestionPipelineProvider).ingest(
            IncomingSms(
              sender: _senderController.text.trim(),
              body: _bodyController.text,
              receivedAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
              smsInboxId: null,
              source: TxnSource.smsLive,
            ),
          );
      if (!mounted) return;
      setState(() {
        _lastOutcome = outcome;
      });
    } on ArgumentError catch (error) {
      if (!mounted) return;
      setState(() {
        _lastOutcome = null;
        _errorMessage =
            error.message?.toString() ?? 'Check sender and SMS body.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _lastOutcome = null;
        _errorMessage = 'Could not save that message locally. Try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  String _describeOutcome(IngestOutcome outcome) {
    return switch (outcome) {
      IngestOutcome.newTransaction =>
        'Outcome: newTransaction — Saved a new transaction to your ledger.',
      IngestOutcome.mergedExisting =>
        'Outcome: mergedExisting — Linked to an existing transaction.',
      IngestOutcome.duplicateRaw =>
        'Outcome: duplicateRaw — This exact message was already captured.',
      IngestOutcome.ignoredNonTransaction =>
        'Outcome: ignoredNonTransaction — Ignored OTP or promotional message.',
      IngestOutcome.unrecognised =>
        'Outcome: unrecognised — Saved raw message for future parser review.',
      IngestOutcome.notATransaction =>
        'Outcome: notATransaction — Recognised as non-transactional notice.',
    };
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const Scaffold(
        body: SizedBox.shrink(),
      );
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Paste SMS (Debug)'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const ValueKey('paste_sms_sender_field'),
                    controller: _senderController,
                    enabled: !_submitting,
                    decoration: const InputDecoration(
                      labelText: 'Sender',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const ValueKey('paste_sms_body_field'),
                    controller: _bodyController,
                    enabled: !_submitting,
                    minLines: 4,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      labelText: 'SMS body',
                      hintText: 'Paste an MTN MoMo message...',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _submitting ? null : _onIngestPressed,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Ingest SMS'),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                  if (_lastOutcome != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _describeOutcome(_lastOutcome!),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
