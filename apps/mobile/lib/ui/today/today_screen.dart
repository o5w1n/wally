import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/accra_cycle.dart';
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
import 'today_celebration.dart';
import 'today_hero.dart';
import 'today_wally.dart';

/// Text scale at which multi-column strips stack vertically (A11Y-5).
const double _stackedTextScale = 1.5;

/// Today home screen: full-bleed Safe-to-Spend hero, calm celebration card,
/// frameless cycle strip, MoMo balance / Spending link, Unrecognised row, and recent activity.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _heroKey = GlobalKey();
  final ValueNotifier<bool> _heroUnderStatusBar = ValueNotifier<bool>(true);
  double _lastHeroHeight = 0;
  bool _toSortJustCleared = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateStatusBarBackdrop);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_updateStatusBarBackdrop)
      ..dispose();
    _heroUnderStatusBar.dispose();
    super.dispose();
  }

  void _updateStatusBarBackdrop() {
    if (!mounted || !_scrollController.hasClients) return;
    final box = _heroKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      _lastHeroHeight = box.size.height;
    }
    final topInset = MediaQuery.paddingOf(context).top;
    final threshold = _lastHeroHeight > 0
        ? (_lastHeroHeight - topInset).clamp(0.0, double.infinity)
        : 0.0;
    final underHero = _scrollController.offset < threshold;
    if (_heroUnderStatusBar.value != underHero) {
      _heroUnderStatusBar.value = underHero;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<int>>(toSortCountProvider, (prev, next) {
      final prevCount = prev?.asData?.value ?? 0;
      final nextCount = next.asData?.value ?? 0;
      if (prevCount > 0 && nextCount == 0 && !_toSortJustCleared) {
        setState(() => _toSortJustCleared = true);
      } else if (nextCount > 0 && _toSortJustCleared) {
        setState(() => _toSortJustCleared = false);
      }
    });

    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final blur = appState?.balanceBlur ?? false;
    final permissionState = appState?.smsPermissionState;
    final plan = ref.watch(budgetPlanStreamProvider).asData?.value;
    final prevCycleRows =
        ref.watch(cycleTransactionsByOffsetProvider(-1)).asData?.value ??
        const <TransactionWithCategory>[];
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
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);

    final showPermissionBanner =
        permissionState == SmsPermissionState.denied ||
        permissionState == SmsPermissionState.revoked ||
        permissionState == SmsPermissionState.restricted;

    final dismissed = ref.watch(dismissedCelebrationsProvider);
    final TodayCelebration? activeCelebration;
    VoidCallback? onDismissCelebration;
    if (_toSortJustCleared) {
      activeCelebration = TodayCelebration.toSortCleared;
      onDismissCelebration = () => setState(() => _toSortJustCleared = false);
    } else {
      final cycleCelebration = TodayCelebration.previousCycleUnderBudget(
        plan: plan,
        nowUtc: nowUtc,
        prevCycleRows: prevCycleRows,
        blur: blur,
      );
      if (cycleCelebration != null &&
          !dismissed.contains(cycleCelebration.id)) {
        activeCelebration = cycleCelebration;
        onDismissCelebration = () => ref
            .read(dismissedCelebrationsProvider.notifier)
            .dismiss(cycleCelebration.id);
      } else {
        activeCelebration = null;
      }
    }

    final recent = transactions.take(5).toList();
    final tone = todayHeroTone(safeSnapshot);
    final cycleDates = safeSnapshot == null
        ? null
        : AccraCycle.formatShortDateRange(safeSnapshot.cycle);
    void toggleBlur() =>
        ref.read(databaseProvider).appStateDao.setBalanceBlur(!blur);

    // Fallback once the hero scrolls away; the hero's style wins while under the status bar.
    final canvasBar =
        (theme.brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent);
    final heroBar = todayHeroStatusBarStyle(tone);
    final topInset = MediaQuery.paddingOf(context).top;

    return ValueListenableBuilder<bool>(
      valueListenable: _heroUnderStatusBar,
      builder: (context, underHero, child) =>
          AnnotatedRegion<SystemUiOverlayStyle>(
            value: underHero ? heroBar : canvasBar,
            child: child!,
          ),
      child: Scaffold(
        key: const ValueKey('today_screen'),
        body: Stack(
          children: [
            WallyLoadGate(
              isLoading: isLoading,
              skeleton: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  TodayHeroFrame(
                    tone: tone,
                    blur: blur,
                    cycleDates: cycleDates,
                    annotateStatusBar: false,
                    onToggleBlur: toggleBlur,
                    child: const _HeroPlaceholder(),
                  ),
                  const SizedBox(height: 24),
                  const WallyListSkeleton(rows: 5, shrinkWrap: true),
                ],
              ),
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  TodayHeroFrame(
                    key: _heroKey,
                    tone: tone,
                    blur: blur,
                    cycleDates: cycleDates,
                    annotateStatusBar: false,
                    onToggleBlur: toggleBlur,
                    child: _TodayHeroCard(
                      safeAsync: safeAsync,
                      tone: tone,
                      latestBalance: latestBalance,
                      blur: blur,
                      nowUtc: nowUtc,
                      toSortCount: toSortCount,
                      latestOccurredAtMs: transactions.isEmpty
                          ? null
                          : transactions.first.transaction.occurredAt,
                      wallyBody: tone == TodayHeroTone.blush
                          ? brand.paper
                          : null,
                      onSetBudget: () => showBudgetEditorSheet(context),
                      onTapToSort: () => context.go('/activity?tab=to_sort'),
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
                  if (activeCelebration != null) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TodayCelebrationCard(
                        celebration: activeCelebration,
                        onDismiss: onDismissCelebration!,
                      ),
                    ),
                  ],
                  if (safeSnapshot != null) ...[
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _CycleMetricsStrip(
                        key: const ValueKey('today_cycle_strip'),
                        totals: safeSnapshot.totals,
                        blur: blur,
                        onTap: () => context.push('/spending'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    _MoMoBalanceSpendingRow(
                      key: const ValueKey('today_momo_balance_row'),
                      summaryOnly:
                          safeSnapshot.mode == SafeToSpendMode.summaryOnly,
                      latestBalance: latestBalance,
                      blur: blur,
                      nowUtc: nowUtc,
                      onTap: () => context.push('/spending'),
                    ),
                    if (safeSnapshot.totals.cashPoolRemaining > 0) ...[
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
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
                  if (unrecognisedCount > 0) ...[
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    _TodayActionRow(
                      key: const ValueKey('today_unrecognised_badge'),
                      icon: Icons.help_outline,
                      iconColor: semantic.warning,
                      label: '$unrecognisedCount Unrecognised',
                      onTap: () => context.go('/activity?tab=unrecognised'),
                    ),
                  ],
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Recent',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          key: const ValueKey('today_see_all_button'),
                          onPressed: () => context.go('/activity?tab=all'),
                          style: TextButton.styleFrom(
                            foregroundColor: brand.primaryFill,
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
            if (topInset > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topInset,
                child: IgnorePointer(
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _heroUnderStatusBar,
                    builder: (context, underHero, _) => ColoredBox(
                      key: const ValueKey('today_status_bar_backdrop'),
                      color: underHero
                          ? todayHeroFillColor(tone)
                          : theme.scaffoldBackgroundColor,
                    ),
                  ),
                ),
              ),
          ],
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
    required this.tone,
    required this.latestBalance,
    required this.blur,
    required this.nowUtc,
    required this.toSortCount,
    required this.latestOccurredAtMs,
    required this.wallyBody,
    required this.onSetBudget,
    required this.onTapToSort,
  });

  final AsyncValue<SafeToSpendSnapshot> safeAsync;
  final TodayHeroTone tone;
  final Transaction? latestBalance;
  final bool blur;
  final DateTime nowUtc;
  final int toSortCount;
  final int? latestOccurredAtMs;
  final Color? wallyBody;
  final VoidCallback onSetBudget;
  final VoidCallback onTapToSort;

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
    const brand = WallyBrandPalette.light;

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
                        style: theme.textTheme.bodyMedium?.copyWith(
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
                backgroundColor: brand.butter,
                foregroundColor: brand.charcoal,
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text(
                'Set a monthly budget',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (toSortCount > 0) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: _HeroToSortPill(
                  key: const ValueKey('today_to_sort_badge'),
                  count: toSortCount,
                  tone: tone,
                  onTap: onTapToSort,
                ),
              ),
            ],
          ],
        ),
      );
    }

    final isOver = snapshot.isOverBudget;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final dayUnit = snapshot.daysLeft == 1 ? 'day' : 'days';
    final int? pctLeft = isOver
        ? null
        : budgetPercentLeft(
            remainingPesewas: snapshot.remainingPesewas,
            budgetPesewas: snapshot.budgetPesewas!,
          );

    // A11Y-7: TalkBack reads the hero card as one phrase; Wally and the To Sort
    // pill sit outside MergeSemantics so each has its own spoken control label.
    return KeyedSubtree(
      key: const ValueKey('today_safe_to_spend_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeroWithWally(
            wally: _wally(snapshot),
            reserveTop: true,
            child: MergeSemantics(
              child: Padding(
                padding: EdgeInsets.only(
                  right: _HeroWithWally.sideInset(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Safe-to-Spend',
                      semanticsLabel: 'Safe-to-Spend today',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.mutedText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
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
                          trimZeroDecimals: true,
                          style: theme.textTheme.displaySmall?.copyWith(
                            fontSize: 40,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (isOver) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExcludeSemantics(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2, right: 6),
                              child: Icon(
                                Icons.error_outline,
                                size: 18,
                                color: semantic.negative,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              blur
                                  ? 'Over budget · Fees masked'
                                  : 'Over budget by ${Money.formatGhs(snapshot.overByPesewas)} · ${Money.formatGhs(snapshot.totals.fees)} in fees this cycle',
                              semanticsLabel: blur
                                  ? null
                                  : 'Over budget by ${spokenCedis(snapshot.overByPesewas)}, '
                                        '${spokenCedis(snapshot.totals.fees)} in fees this cycle',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: semantic.negative,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${snapshot.daysLeft} $dayUnit left',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ] else if (tone == TodayHeroTone.butter)
                      Text(
                        blur
                            ? '/ day · tap eye icon to show'
                            : '/ day · $pctLeft% of budget left · ${snapshot.daysLeft} $dayUnit left',
                        semanticsLabel: blur
                            ? 'per day, tap eye icon to show'
                            : 'per day, $pctLeft percent of budget left, ${snapshot.daysLeft} $dayUnit left',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    else
                      Text(
                        blur
                            ? '/ day · tap eye icon to show'
                            : '/ day · ${snapshot.daysLeft} $dayUnit left',
                        semanticsLabel: blur
                            ? 'per day, tap eye icon to show'
                            : 'per day, ${snapshot.daysLeft} $dayUnit left',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (toSortCount > 0) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: _HeroToSortPill(
                key: const ValueKey('today_to_sort_badge'),
                count: toSortCount,
                tone: tone,
                onTap: onTapToSort,
              ),
            ),
          ] else if (blur) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Amounts hidden for privacy',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroToSortPill extends StatelessWidget {
  const _HeroToSortPill({
    super.key,
    required this.count,
    required this.tone,
    required this.onTap,
  });

  final int count;
  final TodayHeroTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const brand = WallyBrandPalette.light;
    final pillBg = tone == TodayHeroTone.butter
        ? brand.deepGreen
        : brand.butter;
    final pillFg = tone == TodayHeroTone.butter ? brand.paper : brand.charcoal;

    return Material(
      color: pillBg,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    '$count to sort',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: pillFg,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right, size: 20, color: pillFg),
              ],
            ),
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

class _MoMoBalanceSpendingRow extends StatelessWidget {
  const _MoMoBalanceSpendingRow({
    super.key,
    required this.summaryOnly,
    required this.latestBalance,
    required this.blur,
    required this.nowUtc,
    required this.onTap,
  });

  final bool summaryOnly;
  final Transaction? latestBalance;
  final bool blur;
  final DateTime nowUtc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final balance = latestBalance?.balanceAfterPesewas;

    final Widget body;
    if (summaryOnly) {
      body = Text(
        'Spending by category',
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      );
    } else {
      final subLine = balance != null
          ? 'as of ${AccraTime.formatRelativeDateTime(latestBalance!.occurredAt, nowUtc: nowUtc)} · Spending by category'
          : 'No MoMo balance yet · Spending by category';
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'MoMo balance',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (balance != null)
                WallyMoneyText(
                  balance,
                  blurred: blur,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            subLine,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
            ),
          ),
        ],
      );
    }

    return MergeSemantics(
      child: Semantics(
        hint: 'View spending by category',
        button: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(child: body),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, size: 22, color: brand.primaryFill),
                ],
              ),
            ),
          ),
        ),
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
    final outflowValue = totals.totalOutflow > 0 ? -totals.totalOutflow : 0;

    final content = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StackedMetricRow(
                label: 'Money in',
                pesewas: totals.moneyIn,
                showSign: true,
                blur: blur,
                color: semantic.positive,
              ),
              const SizedBox(height: 8),
              _StackedMetricRow(
                label: 'Outflow',
                pesewas: outflowValue,
                blur: blur,
                color: colors.onSurface,
              ),
              const SizedBox(height: 8),
              _StackedMetricRow(
                label: 'Fees',
                pesewas: totals.fees,
                blur: blur,
                color: semantic.warning,
                labelColor: semantic.warning,
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: _MetricColumn(
                  label: 'Money in',
                  pesewas: totals.moneyIn,
                  showSign: true,
                  blur: blur,
                  color: semantic.positive,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricColumn(
                  label: 'Outflow',
                  pesewas: outflowValue,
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
                  labelColor: semantic.warning,
                ),
              ),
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
    this.showSign = false,
    this.labelColor,
  });

  final String label;
  final int pesewas;
  final bool blur;
  final Color color;
  final bool showSign;
  final Color? labelColor;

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
              color: labelColor ?? semantic.mutedText,
            ),
          ),
          const SizedBox(height: 4),
          WallyMoneyText(
            pesewas,
            blurred: blur,
            showSign: showSign,
            trimZeroDecimals: true,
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
    this.showSign = false,
    this.labelColor,
  });

  final String label;
  final int pesewas;
  final bool blur;
  final Color color;
  final bool showSign;
  final Color? labelColor;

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
                color: labelColor ?? semantic.mutedText,
              ),
            ),
            WallyMoneyText(
              pesewas,
              blurred: blur,
              showSign: showSign,
              trimZeroDecimals: true,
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
