import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/app_providers.dart';

/// Displays real progress during the onboarding inbox scan (ONB-4, FR-03, SEQ-1).
class FirstScanScreen extends ConsumerStatefulWidget {
  const FirstScanScreen({super.key});

  @override
  ConsumerState<FirstScanScreen> createState() => _FirstScanScreenState();
}

class _FirstScanScreenState extends ConsumerState<FirstScanScreen> {
  bool _finishing = false;
  bool _scanTriggered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final scanState = ref.read(scanProgressProvider);
      setState(() {
        _scanTriggered = true;
      });
      if (!scanState.isScanning &&
          scanState.lastSummary == null &&
          scanState.errorMessage == null) {
        ref.read(scanProgressProvider.notifier).runFirstScan();
      }
    });
  }

  Future<void> _retryFirstScan() async {
    setState(() {
      _scanTriggered = true;
    });
    await ref.read(scanProgressProvider.notifier).runFirstScan();
  }

  Future<void> _continueToBudgetSetup() async {
    if (_finishing) return;
    context.go('/onboarding/budget');
  }

  Future<void> _completeManualOnboarding() async {
    if (_finishing) return;
    setState(() {
      _finishing = true;
    });
    try {
      await ref.read(databaseProvider).appStateDao.setOnboardingDone(true);
      if (!mounted) return;
      context.go('/today');
    } finally {
      if (mounted) {
        setState(() {
          _finishing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scanState = ref.watch(scanProgressProvider);
    final summary = scanState.lastSummary;
    final errorMessage = scanState.errorMessage;
    final finishedWithoutSummary =
        _scanTriggered && !scanState.isScanning && summary == null;
    final effectiveError = errorMessage ??
        (finishedWithoutSummary
            ? 'Could not finish reading your MoMo messages. Try again or use manual entry instead.'
            : null);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final double progressValue = scanState.total > 0
        ? (scanState.done / scanState.total).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CircleAvatar(
                      radius: 28,
                      backgroundColor: effectiveError != null &&
                              !scanState.isScanning
                          ? colors.errorContainer
                          : colors.primaryContainer,
                      child: Icon(
                        effectiveError != null && !scanState.isScanning
                            ? Icons.error_outline
                            : summary != null
                                ? Icons.check_circle_outline
                                : Icons.mark_email_read_outlined,
                        color: effectiveError != null && !scanState.isScanning
                            ? colors.onErrorContainer
                            : colors.onPrimaryContainer,
                        size: 28,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (effectiveError != null && !scanState.isScanning) ...[
                    Text(
                      'Could not finish reading messages',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      effectiveError,
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 28),
                    FilledButton(
                      onPressed: _finishing ? null : _retryFirstScan,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Try scan again'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _finishing ? null : _completeManualOnboarding,
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Use manual entry instead'),
                    ),
                  ] else if (summary != null && !scanState.isScanning) ...[
                    Text(
                      'Your MoMo history is ready',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Found ${summary.newTransactions} transactions and ${summary.unrecognised} unrecognised messages',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 32),
                    FilledButton(
                      onPressed: _finishing ? null : _continueToBudgetSetup,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Continue'),
                    ),
                  ] else ...[
                    Text(
                      'Setting up your MoMo ledger',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 20),
                    LinearProgressIndicator(
                      value: progressValue,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Reading your MoMo messages: ${scanState.done} of ${scanState.total}',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Everything stays on your phone.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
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
