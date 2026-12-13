import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../theme/wally_theme.dart';

/// Displays real progress during the onboarding inbox scan and a real payoff (ONB-4, O2).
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
    final effectiveError =
        errorMessage ??
        (finishedWithoutSummary
            ? 'Could not finish reading your MoMo messages. Try again or use manual entry instead.'
            : null);
    final payoff = ref.watch(onboardingReferenceOutflowProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);

    final double progressValue = scanState.total > 0
        ? (scanState.done / scanState.total).clamp(0.0, 1.0)
        : 0.0;

    final hasError = effectiveError != null && !scanState.isScanning;
    final isReady = summary != null && !scanState.isScanning && !hasError;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: CircleAvatar(
                            radius: 28,
                            backgroundColor: hasError
                                ? colors.errorContainer
                                : colors.primaryContainer,
                            child: Icon(
                              hasError
                                  ? Icons.error_outline
                                  : isReady
                                  ? Icons.check_circle_outline
                                  : Icons.mark_email_read_outlined,
                              color: hasError
                                  ? colors.onErrorContainer
                                  : colors.onPrimaryContainer,
                              size: 28,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (hasError) ...[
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
                        ] else if (isReady) ...[
                          Text(
                            'Your MoMo history is ready',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (payoff != null) ...[
                            const SizedBox(height: 24),
                            MergeSemantics(
                              child: Column(
                                key: const ValueKey('first_scan_payoff_block'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    payoff.periodLabel,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: semantic.mutedText,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  WallyMoneyText(
                                    payoff.outflowPesewas,
                                    key: const ValueKey(
                                      'first_scan_payoff_amount',
                                    ),
                                    trimZeroDecimals: true,
                                    style: theme.textTheme.displaySmall
                                        ?.copyWith(
                                          fontSize: 38,
                                          height: 1.15,
                                          fontWeight: FontWeight.w700,
                                          color: colors.onSurface,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Text(
                            'Found ${summary.newTransactions} transactions and ${summary.unrecognised} unrecognised messages',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: semantic.mutedText,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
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
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Everything stays on your phone.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: semantic.mutedText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (hasError)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          onPressed: _finishing ? null : _retryFirstScan,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          child: const Text('Try scan again'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _finishing
                              ? null
                              : _completeManualOnboarding,
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          child: const Text('Use manual entry instead'),
                        ),
                      ],
                    ),
                  )
                else if (isReady)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                    child: FilledButton(
                      onPressed: _finishing ? null : _continueToBudgetSetup,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Continue'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
