import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/ledger_totals.dart';
import '../../domain/safe_to_spend.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../activity/transaction_detail_sheet.dart';
import '../quick_log/quick_log_sheet.dart';
import '../settings/budget_editor_sheet.dart';
import '../shared/enable_capture_sheet.dart';
import '../shared/loading_skeleton.dart';
import '../shared/transaction_row.dart';
import '../theme/wally_theme.dart';
import 'today_hero.dart';
import 'today_wally.dart';

/// Text scale at which multi-column strips stack vertically (A11Y-5).
const double _stackedTextScale = 1.5;

/// Today home screen: single Safe-to-Spend hero (or MoMo balance summary),
/// frameless cycle strip, auto-collapsing triage rows, and recent activity (§8.1 #2).
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final blur = appState?.balanceBlur ?? false;
    final permissionState = appState?.smsPermissionState;
    final safeAsync = ref.watch(safeToSpendProvider);
    final safeSnapshot = safeAsync.asData?.value;
    final toSortAsync = ref.watch(toSortCountProvider);
    final unrecognisedAsync = ref.watch(unrecognisedCountProvider);
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final toSortCount = toSortAsync.asData?.value ?? 0;
    final unrecognisedCount = unrecognisedAsync.asData?.value ?? 0;
    final latestBalance = ref.watch(latestBalanceProvider).asData?.value;
    final transactions =
        transactionsAsync.asData?.value ?? const <TransactionWithCategory>[];
    // One gate for the whole screen: Today appears once, fully assembled,
    // instead of in jolts, and never claims "No transactions yet" mid-load.
    final isLoading = [
      safeAsync,
      toSortAsync,
      unrecognisedAsync,
      transactionsAsync,
    ].any((a) => !a.hasValue && !a.hasError);
    final nowUtc = ref.watch(clockProvider)();
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);

    final showPermissionBanner =
        permissionState == SmsPermissionState.denied ||
        permissionState == SmsPermissionState.revoked ||
        permissionState == SmsPermissionState.restricted;

    final recent = transactions.take(5).toList();
    final tone = todayHeroTone(safeSnapshot);
    void toggleBlur() =>
        ref.read(databaseProvider).appStateDao.setBalanceBlur(!blur);

    // Fallback once the hero scrolls away; the hero's own region wins under it.
    final canvasBar = theme.brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: canvasBar.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        key: const ValueKey('today_screen'),
        body: WallyLoadGate(
          isLoading: isLoading,
          skeleton: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            physics: const NeverScrollableScrollPhysics(),
            children: [
              TodayHeroFrame(
                tone: tone,
                blur: blur,
                onToggleBlur: toggleBlur,
                child: const _HeroPlaceholder(),
              ),
              const SizedBox(height: 24),
              const WallyListSkeleton(rows: 5, shrinkWrap: true),
            ],
          ),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              TodayHeroFrame(
                tone: tone,
                blur: blur,
                onToggleBlur: toggleBlur,
                child: _TodayHeroCard(
                  safeAsync: safeAsync,
                  latestBalance: latestBalance,
                  blur: blur,
                  nowUtc: nowUtc,
                  toSortCount: toSortCount,
                  latestOccurredAtMs: transactions.isEmpty
                      ? null
                      : transactions.first.transaction.occurredAt,
                  wallyBody: tone == TodayHeroTone.blush
                      ? const Color(0xFFFFFBF2)
                      : null,
                  onSetBudget: () => showBudgetEditorSheet(context),
                ),
              ),
              if (showPermissionBanner) ...[
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _CompactCaptureBanner(
                    key: const ValueKey('today_permission_banner'),
                    revoked: permissionState == SmsPermissionState.revoked,
                    onTap: () => showEnableCaptureSheet(
                      context,
                      permissionState: permissionState,
                    ),
                  ),
                ),
              ],
              if (safeSnapshot != null) ...[
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _CycleMetricsStrip(
                    key: const ValueKey('today_cycle_strip'),
                    totals: safeSnapshot.totals,
                    blur: blur,
                    onTap: () => context.push('/spending'),
                  ),
                ),
                if (safeSnapshot.totals.cashPoolRemaining > 0) ...[
                  const SizedBox(height: 12),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(height: 1),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: MergeSemantics(
                      child: SizedBox(
                        key: const ValueKey('today_cash_pool_row'),
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              'Cash on hand',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: semantic.mutedText,
                              ),
                            ),
                            WallyMoneyText(
                              safeSnapshot.totals.cashPoolRemaining,
                              key: const ValueKey('today_cash_pool_amount'),
                              blurred: blur,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
              if (toSortCount > 0 || unrecognisedCount > 0) ...[
                const SizedBox(height: 24),
                const Divider(height: 1),
                if (toSortCount > 0)
                  _TodayActionRow(
                    key: const ValueKey('today_to_sort_badge'),
                    icon: Icons.sort,
                    iconColor: semantic.warning,
                    label: '$toSortCount To Sort',
                    onTap: () => context.go('/activity?tab=to_sort'),
                  ),
                if (toSortCount > 0 && unrecognisedCount > 0)
                  const Divider(height: 1, indent: 16, endIndent: 16),
                if (unrecognisedCount > 0)
                  _TodayActionRow(
                    key: const ValueKey('today_unrecognised_badge'),
                    icon: Icons.help_outline,
                    iconColor: semantic.warning,
                    label: '$unrecognisedCount Unrecognised',
                    onTap: () => context.go('/activity?tab=unrecognised'),
                  ),
                const Divider(height: 1),
              ],
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Recent activity',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: semantic.mutedText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('today_see_all_button'),
                      onPressed: () => context.go('/activity?tab=all'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      child: const Text('See all'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              if (recent.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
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
                )
              else
                Column(
                  children: [
                    for (var i = 0; i < recent.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                      TransactionRow(
                        item: recent[i],
                        blur: blur,
                        nowUtc: nowUtc,
                        onTap: () => showTransactionDetailSheet(
                          context,
                          item: recent[i],
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroPlaceholder extends StatelessWidget {
  const _HeroPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(height: 112);
  }
}

class _CompactCaptureBanner extends StatelessWidget {
  const _CompactCaptureBanner({
    super.key,
    required this.revoked,
    required this.onTap,
  });

  final bool revoked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return Material(
      color: semantic.warningContainer,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(
                  Icons.sms_failed_outlined,
                  size: 20,
                  color: semantic.onWarningContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    revoked
                        ? 'MoMo capture was turned off · Turn on'
                        : 'MoMo capture is off · Turn on',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: semantic.onWarningContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: semantic.onWarningContainer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TodayHeroCard extends StatelessWidget {
  const _TodayHeroCard({
    required this.safeAsync,
    required this.latestBalance,
    required this.blur,
    required this.nowUtc,
    required this.toSortCount,
    required this.latestOccurredAtMs,
    required this.wallyBody,
    required this.onSetBudget,
  });

  final AsyncValue<SafeToSpendSnapshot> safeAsync;
  final Transaction? latestBalance;
  final bool blur;
  final DateTime nowUtc;
  final int toSortCount;
  final int? latestOccurredAtMs;
  final Color? wallyBody;
  final VoidCallback onSetBudget;

  Widget _wally(SafeToSpendSnapshot snapshot) => TodayWally(
    blur: blur,
    isOverBudget: snapshot.isOverBudget,
    overByPesewas: snapshot.overByPesewas,
    toSortCount: toSortCount,
    latestOccurredAtMs: latestOccurredAtMs,
    nowUtc: nowUtc,
    bodyColor: wallyBody,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);

    final snapshot = safeAsync.asData?.value;
    if (snapshot == null) {
      return const _HeroPlaceholder();
    }

    if (snapshot.mode == SafeToSpendMode.summaryOnly) {
      return KeyedSubtree(
        key: const ValueKey('today_summary_hero_card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _HeroWithWally(
              wally: _wally(snapshot),
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MoMo balance',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: semantic.mutedText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (latestBalance?.balanceAfterPesewas != null) ...[
                      WallyMoneyText(
                        latestBalance!.balanceAfterPesewas!,
                        blurred: blur,
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontSize: 38,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'as of ${AccraTime.formatRelativeDateTime(latestBalance!.occurredAt, nowUtc: nowUtc)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: semantic.mutedText,
                        ),
                      ),
                    ] else
                      Text(
                        'No MoMo balance yet',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: semantic.mutedText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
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
      );
    }

    final isOver = snapshot.isOverBudget;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    // A11Y-7: TalkBack reads the card as one phrase; Wally is his own image.
    return KeyedSubtree(
      key: const ValueKey('today_safe_to_spend_card'),
      child: _HeroWithWally(
        wally: _wally(snapshot),
        reserveTop: true,
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  right: _HeroWithWally.sideInset(context),
                ),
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
                              color: isOver
                                  ? semantic.negative
                                  : semantic.positive,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${snapshot.daysLeft} ${snapshot.daysLeft == 1 ? 'day' : 'days'} left',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: semantic.mutedText,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : WallyMotion.heroTick,
                      switchInCurve: WallyMotion.easeOut,
                      switchOutCurve: WallyMotion.easeOut,
                      // Keyed on the amount only: hiding amounts is a privacy action
                      // and must swap instantly, never crossfade the real figure.
                      child: Align(
                        key: ValueKey(snapshot.safeTodayPesewas),
                        alignment: Alignment.centerLeft,
                        child: WallyMoneyText(
                          snapshot.safeTodayPesewas,
                          blurred: blur,
                          trimZeroDecimals: !isOver,
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontSize: 40,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: isOver
                                ? semantic.negative
                                : colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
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
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),
              _HeroBalanceFooter(
                latestBalance: latestBalance,
                blur: blur,
                nowUtc: nowUtc,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// MAS-2: Wally sits top-right, clear of the hero text, and drops below it
/// once text is scaled up so nothing ever overlaps.
class _HeroWithWally extends StatelessWidget {
  const _HeroWithWally({
    required this.wally,
    required this.child,
    this.reserveTop = false,
  });

  static const double _slot = 84;
  static const double _gap = 8;

  final Widget wally;
  final Widget child;

  /// Keeps only the top rows clear (the footer runs full width underneath).
  final bool reserveTop;

  static bool _isStacked(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;

  /// Right inset the hero's top rows keep so they never run under Wally.
  static double sideInset(BuildContext context) =>
      _isStacked(context) ? 0 : _slot + _gap;

  @override
  Widget build(BuildContext context) {
    if (_isStacked(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          child,
          Align(alignment: Alignment.centerRight, child: wally),
        ],
      );
    }
    if (!reserveTop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: child),
          const SizedBox(width: _gap),
          wally,
        ],
      );
    }
    return Stack(
      children: [
        child,
        Positioned(top: 0, right: 0, child: wally),
      ],
    );
  }
}

class _HeroBalanceFooter extends StatelessWidget {
  const _HeroBalanceFooter({
    required this.latestBalance,
    required this.blur,
    required this.nowUtc,
  });

  final Transaction? latestBalance;
  final bool blur;
  final DateTime nowUtc;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;
    final balance = latestBalance?.balanceAfterPesewas;

    final label = Text(
      'MoMo balance',
      style: theme.textTheme.bodyMedium?.copyWith(color: semantic.mutedText),
    );

    if (balance == null) {
      final emptyText = Text(
        'No MoMo balance yet',
        style: theme.textTheme.bodyMedium?.copyWith(color: semantic.mutedText),
      );
      if (stacked) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [label, const SizedBox(height: 2), emptyText],
        );
      }
      return SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [label, emptyText],
        ),
      );
    }

    final amount = WallyMoneyText(
      balance,
      blurred: blur,
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );
    final freshness = Text(
      'as of ${AccraTime.formatRelativeDateTime(latestBalance!.occurredAt, nowUtc: nowUtc)}',
      style: theme.textTheme.bodySmall?.copyWith(color: semantic.mutedText),
    );

    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [label, const SizedBox(height: 2), amount, freshness],
      );
    }

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          label,
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [amount, freshness],
          ),
        ],
      ),
    );
  }
}

class _CycleMetricsStrip extends StatelessWidget {
  const _CycleMetricsStrip({
    super.key,
    required this.totals,
    required this.blur,
    required this.onTap,
  });

  final PeriodTotals totals;
  final bool blur;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final colors = theme.colorScheme;
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;

    final content = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StackedMetricRow(
                label: 'Money in',
                pesewas: totals.moneyIn,
                blur: blur,
                color: semantic.positive,
              ),
              const SizedBox(height: 8),
              _StackedMetricRow(
                label: 'Outflow',
                pesewas: totals.totalOutflow,
                blur: blur,
                color: colors.onSurface,
              ),
              const SizedBox(height: 8),
              _StackedMetricRow(
                label: 'Fees',
                pesewas: totals.fees,
                blur: blur,
                color: semantic.warning,
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: _MetricColumn(
                  label: 'Money in',
                  pesewas: totals.moneyIn,
                  blur: blur,
                  color: semantic.positive,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricColumn(
                  label: 'Outflow',
                  pesewas: totals.totalOutflow,
                  blur: blur,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricColumn(
                  label: 'Fees',
                  pesewas: totals.fees,
                  blur: blur,
                  color: semantic.warning,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, size: 20, color: semantic.mutedText),
            ],
          );

    return MergeSemantics(
      child: Semantics(
        hint: 'View spending by category',
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: content,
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

class _StackedMetricRow extends StatelessWidget {
  const _StackedMetricRow({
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
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.mutedText,
              ),
            ),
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
      ),
    );
  }
}

class _TodayActionRow extends StatelessWidget {
  const _TodayActionRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 20, color: semantic.mutedText),
            ],
          ),
        ),
      ),
    );
  }
}
