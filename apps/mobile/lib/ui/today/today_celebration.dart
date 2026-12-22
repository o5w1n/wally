import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../data/db/wally_database.dart';
import '../../domain/accra_cycle.dart';
import '../../domain/ledger_totals.dart';
import '../shared/wally_if_shown.dart';
import '../shared/wally_mascot.dart';
import '../theme/wally_theme.dart';

const double _stackedTextScale = 1.5;

/// Data model for a calm celebration card on Today (MAS-3, motion-spec §4).
@immutable
class TodayCelebration {
  const TodayCelebration({
    required this.id,
    required this.title,
    required this.body,
    required this.mascotLabel,
  });

  final String id;
  final String title;
  final String body;
  final String mascotLabel;

  static const TodayCelebration toSortCleared = TodayCelebration(
    id: 'to_sort_cleared',
    title: 'All sorted',
    body: 'Every MoMo send is sorted for now.',
    mascotLabel: 'Wally celebrates: all sorted',
  );

  /// Returns a calm wrap-up celebration during the first 3 days of the new
  /// cycle when the previous cycle had activity and finished under budget.
  static TodayCelebration? previousCycleUnderBudget({
    required BudgetPlanData? plan,
    required DateTime nowUtc,
    required List<TransactionWithCategory> prevCycleRows,
    required bool blur,
  }) {
    final budget = plan?.budgetPesewas;
    if (plan == null ||
        budget == null ||
        budget <= 0 ||
        prevCycleRows.isEmpty) {
      return null;
    }
    final currentCycle = AccraCycle.forInstant(nowUtc, plan.cycleStartDay);
    final accraNow = nowUtc.toUtc();
    final todayMidnight = DateTime.utc(
      accraNow.year,
      accraNow.month,
      accraNow.day,
    );
    final cycleStart = DateTime.fromMillisecondsSinceEpoch(
      currentCycle.range.startUtcMs,
      isUtc: true,
    );
    final dayOfCycle = todayMidnight.difference(cycleStart).inDays + 1;
    if (dayOfCycle < 1 || dayOfCycle > 3) return null;

    final totals = LedgerTotals.computeFromRows(
      prevCycleRows,
      cashPoolRemaining: 0,
    );
    final savedPesewas = budget - totals.totalOutflow;
    if (savedPesewas <= 0) return null;

    final prevCycle = AccraCycle.forOffset(nowUtc, plan.cycleStartDay, -1);
    final titlePrefix = AccraCycle.formatPreviousCycleTitle(
      prevCycle,
      plan.cycleStartDay,
    );
    return TodayCelebration(
      id: 'cycle_${prevCycle.range.startUtcMs}',
      title: '$titlePrefix finished under budget',
      body: blur
          ? 'You stayed under budget.'
          : 'You stayed ${Money.formatGhs(savedPesewas, trimZeroDecimals: true)} under budget.',
      mascotLabel: 'Wally celebrates: $titlePrefix finished under budget',
    );
  }
}

/// Remembers celebrations dismissed during the current session.
class DismissedCelebrationsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void dismiss(String id) {
    state = {...state, id};
  }
}

final dismissedCelebrationsProvider =
    NotifierProvider<DismissedCelebrationsNotifier, Set<String>>(
      DismissedCelebrationsNotifier.new,
    );

/// Calm Butter celebration card with standalone Wally (frame 05, no confetti).
class TodayCelebrationCard extends StatefulWidget {
  const TodayCelebrationCard({
    super.key,
    required this.celebration,
    required this.onDismiss,
  });

  final TodayCelebration celebration;
  final VoidCallback onDismiss;

  @override
  State<TodayCelebrationCard> createState() => _TodayCelebrationCardState();
}

class _TodayCelebrationCardState extends State<TodayCelebrationCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _fade = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.08),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      _started = true;
    } else if (!_started) {
      _started = true;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const brand = WallyBrandPalette.light;
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;

    final mascot = WallyMascot(
      mood: WallyMood.celebrating,
      size: 64,
      semanticLabel: widget.celebration.mascotLabel,
    );

    final copyAndAction = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.celebration.title,
          style: theme.textTheme.titleMedium?.copyWith(
            color: brand.charcoal,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          widget.celebration.body,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: brand.onButterMuted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('today_celebration_dismiss'),
            onPressed: widget.onDismiss,
            style: TextButton.styleFrom(
              foregroundColor: brand.deepGreen,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: const Text(
              'Dismiss',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );

    final card = Material(
      key: const ValueKey('today_celebration_card'),
      color: brand.butter,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WallyIfShown(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: mascot,
                    ),
                  ),
                  copyAndAction,
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  WallyIfShown(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: mascot,
                    ),
                  ),
                  Expanded(child: copyAndAction),
                ],
              ),
      ),
    );

    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: card),
    );
  }
}
