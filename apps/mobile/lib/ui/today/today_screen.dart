import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/safe_to_spend.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../activity/transaction_detail_sheet.dart';
import '../quick_log/quick_log_sheet.dart';
import '../shared/transaction_row.dart';
import '../settings/budget_editor_sheet.dart';
import '../theme/wally_theme.dart';

/// Today home screen: Safe-to-Spend hero, To Sort & Unrecognised badges,
/// MoMo balance, cycle fees, cash pool, and recent transactions (§8.1 #2).
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  Future<void> _onEnableCapture(
    BuildContext context,
    WidgetRef ref,
    SmsPermissionState? permissionState,
  ) async {
    final bridge = ref.read(smsBridgeProvider);
    final dao = ref.read(databaseProvider).appStateDao;
    try {
      if (permissionState == SmsPermissionState.revoked) {
        await bridge.openAppSettings();
        if (!context.mounted) return;
        if (await bridge.checkPermission()) {
          await dao.setSmsPermissionState(SmsPermissionState.granted);
          if (context.mounted) {
            await ref.read(scanProgressProvider.notifier).runCatchUp();
          }
        }
        return;
      }
      final outcome = await bridge.requestPermission();
      if (!context.mounted) return;
      switch (outcome) {
        case PermissionRequestOutcome.granted:
          await dao.setSmsPermissionState(SmsPermissionState.granted);
          if (context.mounted) {
            await ref.read(scanProgressProvider.notifier).runCatchUp();
          }
        case PermissionRequestOutcome.restricted:
          await dao.setSmsPermissionState(SmsPermissionState.restricted);
          await bridge.openAppSettings();
        case PermissionRequestOutcome.denied:
          await dao.setSmsPermissionState(SmsPermissionState.denied);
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
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final blur = appState?.balanceBlur ?? false;
    final permissionState = appState?.smsPermissionState;
    final safeAsync = ref.watch(safeToSpendProvider);
    final toSortCount = ref.watch(toSortCountProvider).asData?.value ?? 0;
    final unrecognisedCount =
        ref.watch(unrecognisedCountProvider).asData?.value ?? 0;
    final latestBalance = ref.watch(latestBalanceProvider).asData?.value;
    final transactions =
        ref.watch(transactionsStreamProvider).asData?.value ??
        const <TransactionWithCategory>[];
    final nowUtc = ref.watch(clockProvider)();
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);

    final showPermissionBanner =
        permissionState == SmsPermissionState.denied ||
        permissionState == SmsPermissionState.revoked ||
        permissionState == SmsPermissionState.restricted;

    final recent = transactions.take(5).toList();

    return Scaffold(
      key: const ValueKey('today_screen'),
      appBar: AppBar(
        title: const Text('Today'),
        actions: [
          IconButton(
            key: const ValueKey('today_balance_blur_button'),
            tooltip: blur ? 'Show amounts' : 'Hide amounts',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(
              blur ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            ),
            onPressed: () {
              ref.read(databaseProvider).appStateDao.setBalanceBlur(!blur);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (showPermissionBanner) ...[
            Card(
              key: const ValueKey('today_permission_banner'),
              color: semantic.warningContainer,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      permissionState == SmsPermissionState.revoked
                          ? 'SMS permission was turned off'
                          : 'Manual mode: SMS capture is off',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: semantic.onWarningContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Allow MoMo SMS access to track transactions automatically, or keep logging manually.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.onWarningContainer,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonal(
                      onPressed: () =>
                          _onEnableCapture(context, ref, permissionState),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      child: const Text('Turn on MoMo capture'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          _SafeToSpendHeroCard(
            safeAsync: safeAsync,
            blur: blur,
            onSetBudget: () => showBudgetEditorSheet(context),
          ),
          if (toSortCount > 0 || unrecognisedCount > 0) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (toSortCount > 0)
                  ActionChip(
                    key: const ValueKey('today_to_sort_badge'),
                    avatar: Icon(Icons.sort, size: 18, color: semantic.warning),
                    label: Text(
                      '$toSortCount To Sort',
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    onPressed: () => context.go('/activity?tab=to_sort'),
                  ),
                if (unrecognisedCount > 0)
                  ActionChip(
                    key: const ValueKey('today_unrecognised_badge'),
                    avatar: Icon(
                      Icons.help_outline,
                      size: 18,
                      color: semantic.warning,
                    ),
                    label: Text(
                      '$unrecognisedCount Unrecognised',
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    onPressed: () => context.go('/activity?tab=unrecognised'),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          _BalanceAndCycleStatsCard(
            latestBalance: latestBalance,
            safeSnapshot: safeAsync.asData?.value,
            blur: blur,
            nowUtc: nowUtc,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent activity',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('today_see_all_button'),
                onPressed: () => context.go('/activity?tab=all'),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('See all'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (recent.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'No transactions yet. New MoMo alerts appear automatically, or you can quick-log cash spending.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.mutedText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: () => showQuickLogSheet(context),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Quick-log spending'),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < recent.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    TransactionRow(
                      item: recent[i],
                      blur: blur,
                      nowUtc: nowUtc,
                      onTap: () =>
                          showTransactionDetailSheet(context, item: recent[i]),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SafeToSpendHeroCard extends StatelessWidget {
  const _SafeToSpendHeroCard({
    required this.safeAsync,
    required this.blur,
    required this.onSetBudget,
  });

  final AsyncValue<SafeToSpendSnapshot> safeAsync;
  final bool blur;
  final VoidCallback onSetBudget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);

    final snapshot = safeAsync.asData?.value;
    if (snapshot == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: SizedBox(height: 88),
        ),
      );
    }

    if (snapshot.mode == SafeToSpendMode.summaryOnly) {
      return Card(
        key: const ValueKey('today_summary_hero_card'),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'This cycle',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: semantic.mutedText,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricColumn(
                      label: 'Money in',
                      pesewas: snapshot.totals.moneyIn,
                      blur: blur,
                      color: semantic.positive,
                    ),
                  ),
                  Expanded(
                    child: _MetricColumn(
                      label: 'Outflow',
                      pesewas: snapshot.totals.totalOutflow,
                      blur: blur,
                      color: colors.onSurface,
                    ),
                  ),
                  Expanded(
                    child: _MetricColumn(
                      label: 'Fees',
                      pesewas: snapshot.totals.fees,
                      blur: blur,
                      color: semantic.warning,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                key: const ValueKey('today_set_budget_button'),
                onPressed: onSetBudget,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Set a monthly budget'),
              ),
            ],
          ),
        ),
      );
    }

    final isOver = snapshot.isOverBudget;
    // A11Y-7: TalkBack reads the card as one phrase.
    return MergeSemantics(
      child: Card(
        key: const ValueKey('today_safe_to_spend_card'),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Safe-to-Spend today',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: isOver ? semantic.negative : semantic.positive,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${snapshot.daysLeft} ${snapshot.daysLeft == 1 ? 'day' : 'days'} left',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.mutedText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              WallyMoneyText(
                snapshot.safeTodayPesewas,
                blurred: blur,
                trimZeroDecimals: !isOver,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isOver ? semantic.negative : colors.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              if (isOver)
                Text(
                  blur
                      ? 'Over budget · Fees masked'
                      : 'Over budget by ${Money.formatGhs(snapshot.overByPesewas)} · ${Money.formatGhs(snapshot.totals.fees)} in fees this cycle',
                  semanticsLabel: blur
                      ? null
                      : 'Over budget by ${spokenCedis(snapshot.overByPesewas)}, '
                            '${spokenCedis(snapshot.totals.fees)} in fees this cycle',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: semantic.negative,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )
              else
                Text(
                  blur
                      ? 'Budget remaining masked'
                      : '${Money.formatGhs(snapshot.remainingPesewas)} left of ${Money.formatGhs(snapshot.budgetPesewas!)}',
                  semanticsLabel: blur
                      ? null
                      : '${spokenCedis(snapshot.remainingPesewas)} left of '
                            '${spokenCedis(snapshot.budgetPesewas!)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: semantic.mutedText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.label,
    required this.pesewas,
    required this.blur,
    required this.color,
  });

  final String label;
  final int pesewas;
  final bool blur;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
            ),
          ),
          const SizedBox(height: 4),
          WallyMoneyText(
            pesewas,
            blurred: blur,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceAndCycleStatsCard extends StatelessWidget {
  const _BalanceAndCycleStatsCard({
    required this.latestBalance,
    required this.safeSnapshot,
    required this.blur,
    required this.nowUtc,
  });

  final Transaction? latestBalance;
  final SafeToSpendSnapshot? safeSnapshot;
  final bool blur;
  final DateTime nowUtc;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final fees = safeSnapshot?.totals.fees ?? 0;
    final cashPool = safeSnapshot?.totals.cashPoolRemaining ?? 0;

    // A11Y-7: TalkBack reads the card as one phrase.
    return MergeSemantics(
      child: Card(
        key: const ValueKey('today_momo_balance_card'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MoMo balance',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: semantic.mutedText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (latestBalance?.balanceAfterPesewas != null) ...[
                          WallyMoneyText(
                            latestBalance!.balanceAfterPesewas!,
                            blurred: blur,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'as of ${AccraTime.formatRelativeDateTime(latestBalance!.occurredAt, nowUtc: nowUtc)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: semantic.mutedText,
                            ),
                          ),
                        ] else
                          Text(
                            'No MoMo balance yet',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: semantic.mutedText,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Fees this cycle',
                          textAlign: TextAlign.end,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: semantic.mutedText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        WallyMoneyText(
                          fees,
                          blurred: blur,
                          textAlign: TextAlign.end,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: semantic.warning,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (cashPool > 0) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Cash pool remaining',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    WallyMoneyText(
                      cashPool,
                      blurred: blur,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
