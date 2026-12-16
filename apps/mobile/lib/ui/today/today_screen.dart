import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/accra_cycle.dart';
import '../../domain/safe_to_spend.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../activity/transaction_detail_sheet.dart';
import '../quick_log/quick_log_sheet.dart';
import '../settings/budget_editor_sheet.dart';
import '../shared/enable_capture_sheet.dart';
import '../shared/loading_skeleton.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_motion_widgets.dart';
import '../theme/wally_theme.dart';
import 'today_celebration.dart';
import 'today_hero.dart';
import 'today_hero_card.dart';
import 'today_sections.dart';

/// Today home screen: full-bleed Safe-to-Spend hero, calm celebration card,
/// frameless cycle strip, MoMo balance / Spending link, Unrecognised row, and recent activity.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _heroKey = GlobalKey();
  final ValueNotifier<bool> _heroUnderStatusBar = ValueNotifier<bool>(true);
  late final AnimationController _recentEntranceController;
  double _lastHeroHeight = 0;
  bool _toSortJustCleared = false;
  bool _heroAnimatedOnce = false;
  bool _recentAnimatedOnce = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateStatusBarBackdrop);
    final totalMs =
        WallyStaggeredEntrance.rowDuration.inMilliseconds +
        WallyStaggeredEntrance.staggerDelay.inMilliseconds * 4;
    _recentEntranceController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs),
      value: 0,
    );
  }

  @override
  void dispose() {
    _recentEntranceController.dispose();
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
    if (!isLoading && !_recentAnimatedOnce) {
      _recentAnimatedOnce = true;
      if (recent.isEmpty || MediaQuery.disableAnimationsOf(context)) {
        _recentEntranceController.value = 1.0;
      } else {
        _recentEntranceController.forward(from: 0);
      }
    }

    final tone = todayHeroTone(safeSnapshot);
    final cycleDates = safeSnapshot == null
        ? null
        : AccraCycle.formatShortDateRange(safeSnapshot.cycle);
    void toggleBlur() {
      HapticFeedback.selectionClick();
      ref.read(databaseProvider).appStateDao.setBalanceBlur(!blur);
    }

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
                    child: const TodayHeroPlaceholder(),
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
                    child: TodayHeroCard(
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
                      animateInitialAmount: !_heroAnimatedOnce,
                      onInitialAmountAnimated: () => _heroAnimatedOnce = true,
                      onSetBudget: () => showBudgetEditorSheet(context),
                      onTapToSort: () => context.go('/activity?tab=to_sort'),
                    ),
                  ),
                  if (showPermissionBanner) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TodayCaptureBanner(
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
                      child: TodayCycleMetricsStrip(
                        key: const ValueKey('today_cycle_strip'),
                        totals: safeSnapshot.totals,
                        blur: blur,
                        onTap: () => context.push('/spending'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    TodayMoMoBalanceRow(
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
                    TodayActionRow(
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
                          WallyStaggeredEntrance(
                            controller: _recentEntranceController,
                            index: i,
                            child: TransactionRow(
                              item: recent[i],
                              blur: blur,
                              nowUtc: nowUtc,
                              onTap: () => showTransactionDetailSheet(
                                context,
                                item: recent[i],
                              ),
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
