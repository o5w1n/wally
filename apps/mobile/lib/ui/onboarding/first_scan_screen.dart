import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../../data/db/wally_database.dart';
import '../../ingest/inbox_scanner.dart';
import '../shared/wally_motion_widgets.dart';
import '../theme/wally_theme.dart';
import 'onboarding_illustrations.dart';
import 'scan_card_stack.dart';
import 'wally_mascot_mark.dart';

/// Displays real progress during the onboarding inbox scan (07) and Deep Green payoff (08).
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
    // A repeat scan finds nothing new but still has a ledger to show, so an
    // empty result needs both the count and the stored transactions.
    final ledger = ref.watch(transactionsStreamProvider);
    final foundNoneNow = summary != null && summary.newTransactions == 0;
    final checkingLedger =
        foundNoneNow && !ledger.hasValue && !ledger.hasError;
    final nothingFound =
        foundNoneNow && !checkingLedger && (ledger.value ?? const []).isEmpty;
    final effectiveError =
        errorMessage ??
        (finishedWithoutSummary || (nothingFound && summary.failed > 0)
            ? 'Could not finish reading your MoMo messages. Try again or use manual entry instead.'
            : null);
    final payoff = ref.watch(onboardingReferenceOutflowProvider);
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);

    final double progressValue = scanState.total > 0
        ? (scanState.done / scanState.total).clamp(0.0, 1.0)
        : 0.0;

    final hasError = effectiveError != null && !scanState.isScanning;
    final isReady =
        summary != null &&
        !scanState.isScanning &&
        !hasError &&
        !checkingLedger;

    // Screen 08 (Payoff) always sits on Deep Green in light and dark mode.
    if (isReady) {
      final recent =
          ledger.asData?.value.take(ScanCardStack.maxCards).toList() ??
          const <TransactionWithCategory>[];
      final empty = nothingFound ? emptyScanCopy(summary) : null;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          key: const ValueKey('onboarding_payoff_screen'),
          backgroundColor: brand.deepGreen,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      // Centred in the free space; scrolls only under large text.
                      child: LayoutBuilder(
                        builder: (context, viewport) => SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(24, 40, 24, 16),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: math.max(0, viewport.maxHeight - 56),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (empty != null)
                                  Container(
                                    width: 72,
                                    height: 72,
                                    decoration: BoxDecoration(
                                      color: brand.onGreenInk.withValues(
                                        alpha: 0.12,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.sms_outlined,
                                      size: 32,
                                      color: brand.onGreenInk,
                                    ),
                                  )
                                else if (recent.isEmpty)
                                  const PayoffCheckIllustration(size: 72)
                                else
                                  // Decorative: the count below says what
                                  // was found, and five overlapping cards
                                  // would read as noise to TalkBack.
                                  ExcludeSemantics(
                                    child: ScanCardStack(
                                      key: const ValueKey(
                                        'first_scan_card_stack',
                                      ),
                                      items: recent,
                                    ),
                                  ),
                                const SizedBox(height: 32),
                                Text(
                                  empty?.title ?? 'All done',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.headlineMedium
                                      ?.copyWith(color: brand.onGreenInk),
                                ),
                                if (payoff != null) ...[
                                  const SizedBox(height: 24),
                                  MergeSemantics(
                                    child: Column(
                                      key: const ValueKey(
                                        'first_scan_payoff_block',
                                      ),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        _PayoffCountUpAmount(
                                          targetPesewas: payoff.outflowPesewas,
                                          color: WallyBrandPalette
                                              .dark
                                              .primaryFill,
                                          style: theme.textTheme.displaySmall,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          payoff.periodLabel,
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w500,
                                                color: brand.onGreenInk,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),
                                Text(
                                  empty?.body ??
                                      foundSummary(
                                        summary.newTransactions,
                                        summary.unrecognised,
                                      ),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: brand.onGreenMuted,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          WallyTactilePress(
                            enabled: !_finishing,
                            child: FilledButton(
                              onPressed: _finishing
                                  ? null
                                  : _continueToBudgetSetup,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(56),
                                shape: const StadiumBorder(),
                                backgroundColor: brand.onGreenInk,
                                foregroundColor: brand.deepGreen,
                              ),
                              child: const Text('Continue'),
                            ),
                          ),
                          if (empty != null) ...[
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: _finishing ? null : _retryFirstScan,
                              style: TextButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                foregroundColor: brand.onGreenInk,
                              ),
                              child: const Text('Scan again'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final surfaceOverlay =
        (theme.brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: surfaceOverlay,
      child: Scaffold(
        key: const ValueKey('onboarding_first_scan_screen'),
        backgroundColor: brand.surface,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 56, 24, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (hasError) ...[
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: semantic.warningContainer,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.error_outline,
                                color: semantic.onWarningContainer,
                                size: 36,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Could not finish reading messages',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: brand.ink,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              effectiveError,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: brand.mutedInk,
                              ),
                            ),
                          ] else ...[
                            WallyMascotMark(
                              card2ColorOverride: WallyMascotMark.card2ColorFor(
                                context,
                              ),
                              size: 100,
                              card3Variant: WallyCard3Variant.deepGreen,
                            ),
                            const SizedBox(height: 32),
                            Text(
                              'Setting up your MoMo ledger',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: brand.ink,
                              ),
                            ),
                            const SizedBox(height: 24),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: scanState.total > 0
                                    ? progressValue
                                    : (MediaQuery.disableAnimationsOf(context)
                                          ? 0.0
                                          : null),
                                minHeight: 8,
                                backgroundColor: brand.subtleTrack,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  brand.primaryFill,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              scanState.total > 0
                                  ? 'Reading your MoMo messages: ${scanState.done} of ${scanState.total}'
                                  : 'Checking your MoMo messages...',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: brand.ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Everything stays on your phone.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: brand.mutedInk,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (hasError)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          WallyTactilePress(
                            enabled: !_finishing,
                            child: FilledButton(
                              onPressed: _finishing ? null : _retryFirstScan,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(52),
                                shape: const StadiumBorder(),
                                backgroundColor: brand.primaryFill,
                                foregroundColor: brand.onPrimaryFill,
                              ),
                              child: const Text('Try scan again'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _finishing
                                ? null
                                : _completeManualOnboarding,
                            style: TextButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                              foregroundColor: brand.ink,
                            ),
                            child: const Text('Use manual entry instead'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Counts up integer pesewas once over 600ms with tabular figures (no confetti).
class _PayoffCountUpAmount extends StatefulWidget {
  const _PayoffCountUpAmount({
    required this.targetPesewas,
    required this.color,
    this.style,
  });

  final int targetPesewas;
  final Color color;
  final TextStyle? style;

  @override
  State<_PayoffCountUpAmount> createState() => _PayoffCountUpAmountState();
}

class _PayoffCountUpAmountState extends State<_PayoffCountUpAmount>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _startTarget;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _startTarget = widget.targetPesewas;
    _controller = AnimationController(vsync: this, duration: WallyMotion.count);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    if (MediaQuery.disableAnimationsOf(context) || _startTarget <= 0) {
      _controller.value = 1.0;
    } else {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(covariant _PayoffCountUpAmount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetPesewas != widget.targetPesewas) {
      _startTarget = widget.targetPesewas;
      if (MediaQuery.disableAnimationsOf(context) || _startTarget <= 0) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = widget.style?.copyWith(
      fontFamily: 'Montserrat',
      fontSize: 40,
      height: 1.12,
      fontWeight: FontWeight.w600,
      color: widget.color,
    );

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final eased = WallyMotion.easeOut.transform(_controller.value);
        final displayPesewas = _controller.isCompleted || eased >= 1.0
            ? widget.targetPesewas
            : (widget.targetPesewas * eased).round();
        return WallyMoneyText(
          displayPesewas,
          key: const ValueKey('first_scan_payoff_amount'),
          trimZeroDecimals: true,
          style: baseStyle,
        );
      },
    );
  }
}

/// What the first scan says when it leaves the ledger empty: why, and what
/// happens next.
@visibleForTesting
({String title, String body}) emptyScanCopy(ScanSummary summary) {
  const addYourself = 'You can also add spending yourself with the + button.';
  final unread = summary.unrecognised;
  if (unread > 0) {
    return (
      title: 'No payments read yet',
      body:
          'Wally could not read $unread ${unread == 1 ? 'message' : 'messages'}. '
          'Find ${unread == 1 ? 'it' : 'them'} in Activity, under '
          'Unrecognised.',
    );
  }
  if (summary.scanned > 0) {
    return (
      title: 'No MoMo payments found',
      body:
          'Your texts from MobileMoney have no payments in them yet. New '
          'payments will show up in Wally. $addYourself',
    );
  }
  return (
    title: 'No MoMo messages found',
    body:
        'Wally looked for texts from MobileMoney and found none on this '
        'phone. New ones will show up in Wally. $addYourself',
  );
}

/// ONB-4's end count, without the zero half: "2 transactions found",
/// "1 transaction found · 3 unrecognised".
@visibleForTesting
String foundSummary(int transactions, int unrecognised) {
  final found =
      '$transactions ${transactions == 1 ? 'transaction' : 'transactions'} found';
  return unrecognised > 0 ? '$found · $unrecognised unrecognised' : found;
}
