import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';

/// Milestone 2 plain transaction list and reconciliation verification screen.
class M2LedgerScreen extends ConsumerWidget {
  const M2LedgerScreen({
    super.key,
    this.showDebugToolsOverride,
  });

  final bool? showDebugToolsOverride;

  bool get _showDebugTools => showDebugToolsOverride ?? kDebugMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final scanState = ref.watch(scanProgressProvider);
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final unrecognisedAsync = ref.watch(unrecognisedCountProvider);

    final transactions =
        transactionsAsync.asData?.value ?? const <TransactionWithCategory>[];
    final unrecognisedCount = unrecognisedAsync.asData?.value ?? 0;
    final totalCaptured = transactions.length + unrecognisedCount;

    return Scaffold(
      key: const ValueKey('m2_ledger_screen'),
      appBar: AppBar(
        title: const Text('Wally'),
        actions: [
          if (_showDebugTools)
            IconButton(
              key: const ValueKey('debug_paste_sms_button'),
              tooltip: 'Paste SMS (Debug)',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.bug_report_outlined),
              onPressed: () => context.push('/debug/paste-sms'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CaptureStatusBanner(
                    permissionState: appState?.smsPermissionState,
                    scanState: scanState,
                  ),
                  const SizedBox(height: 12),
                  _ReconciliationCard(
                    transactionCount: transactions.length,
                    unrecognisedCount: unrecognisedCount,
                    totalCaptured: totalCaptured,
                    isScanning: scanState.isScanning,
                    onRescan: () {
                      ref
                          .read(scanProgressProvider.notifier)
                          .runCatchUp(forceFullScan: true);
                    },
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: transactionsAsync.hasError
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Card(
                          elevation: 0,
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'Could not load your saved transactions. Reopen the app or try again.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onErrorContainer,
                                  ),
                            ),
                          ),
                        ),
                      ),
                    )
                  : transactions.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              transactionsAsync.isLoading
                                  ? 'Loading transactions...'
                                  : 'No transactions captured yet.',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: transactions.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            return _TransactionRow(item: transactions[index]);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CaptureStatusBanner extends ConsumerWidget {
  const _CaptureStatusBanner({
    required this.permissionState,
    required this.scanState,
  });

  final SmsPermissionState? permissionState;
  final ScanProgressState scanState;

  Future<void> _onEnableCapture(BuildContext context, WidgetRef ref) async {
    final bridge = ref.read(smsBridgeProvider);
    final appStateDao = ref.read(databaseProvider).appStateDao;

    try {
      if (permissionState == SmsPermissionState.revoked) {
        await bridge.openAppSettings();
        if (!context.mounted) return;
        final granted = await bridge.checkPermission();
        if (!context.mounted) return;
        if (granted) {
          await appStateDao.setSmsPermissionState(SmsPermissionState.granted);
          if (!context.mounted) return;
          await ref.read(scanProgressProvider.notifier).runCatchUp();
        }
        return;
      }

      final outcome = await bridge.requestPermission();
      if (!context.mounted) return;
      switch (outcome) {
        case PermissionRequestOutcome.granted:
          await appStateDao.setSmsPermissionState(SmsPermissionState.granted);
          if (!context.mounted) return;
          await ref.read(scanProgressProvider.notifier).runCatchUp();
        case PermissionRequestOutcome.restricted:
          if (permissionState != SmsPermissionState.restricted) {
            await appStateDao.setSmsPermissionState(
              SmsPermissionState.restricted,
            );
            if (!context.mounted) return;
          }
          await bridge.openAppSettings();
        case PermissionRequestOutcome.denied:
          await appStateDao.setSmsPermissionState(SmsPermissionState.denied);
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Could not update SMS permission. Try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (scanState.isScanning) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Scanning messages: ${scanState.done} of ${scanState.total}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onPrimaryContainer,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (permissionState == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(
              Icons.hourglass_empty_outlined,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Checking capture status...',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }

    final isCaptureOff = permissionState == SmsPermissionState.denied ||
        permissionState == SmsPermissionState.revoked ||
        permissionState == SmsPermissionState.restricted ||
        permissionState == SmsPermissionState.notAsked;

    if (isCaptureOff) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Capture off — tap to grant SMS access',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _onEnableCapture(context, ref),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: colors.onErrorContainer,
              ),
              child: const Text('Enable'),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_outline,
            size: 18,
            color: colors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              scanState.errorMessage ?? 'Up to date',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReconciliationCard extends StatelessWidget {
  const _ReconciliationCard({
    required this.transactionCount,
    required this.unrecognisedCount,
    required this.totalCaptured,
    required this.isScanning,
    required this.onRescan,
  });

  final int transactionCount;
  final int unrecognisedCount;
  final int totalCaptured;
  final bool isScanning;
  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final countStyle = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
      fontWeight: FontWeight.w500,
    );

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text('Transactions: $transactionCount', style: countStyle),
                Text('Unrecognised: $unrecognisedCount', style: countStyle),
                Text('Total captured: $totalCaptured', style: countStyle),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: isScanning ? null : onRescan,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Re-scan inbox'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.item});

  static const Color _inflowEmerald = Color(0xFF0E6F5C);

  final TransactionWithCategory item;

  String _titleFor(Transaction txn) {
    final name = txn.counterpartyName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final ref = txn.reference?.trim();
    if (ref != null && ref.isNotEmpty) return ref;
    return switch (txn.type) {
      TransactionType.transferIn => 'Transfer in',
      TransactionType.bankTransferIn => 'Bank transfer in',
      TransactionType.interest => 'Interest',
      TransactionType.transferOut => 'Transfer out',
      TransactionType.bankTransferOut => 'Bank transfer out',
      TransactionType.airtimeData => 'Airtime & data',
      TransactionType.billPayment => 'Bill payment',
      TransactionType.cashOut => 'Cash out',
      null => 'Transaction',
    };
  }

  String _formatSignedAmount(Transaction txn) {
    if (txn.direction == Direction.inflow) {
      return Money.formatGhs(
        txn.amountPesewas,
        showSign: true,
        trimZeroDecimals: false,
      );
    }
    if (txn.amountPesewas == 0) {
      return '-${Money.formatGhs(0, trimZeroDecimals: false)}';
    }
    return Money.formatGhs(
      -txn.amountPesewas,
      trimZeroDecimals: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final txn = item.transaction;
    final category = item.category;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isInflow = txn.direction == Direction.inflow;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _titleFor(txn),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        category.name,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSecondaryContainer,
                        ),
                      ),
                    ),
                    Text(
                      txn.source.name,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      AccraTime.formatDateTime(txn.occurredAt),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatSignedAmount(txn),
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isInflow ? _inflowEmerald : colors.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (txn.feePesewas > 0) ...[
                const SizedBox(height: 2),
                Text(
                  'Fee ${Money.formatGhs(txn.feePesewas, trimZeroDecimals: false)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
