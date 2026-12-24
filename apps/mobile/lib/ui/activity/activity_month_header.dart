import 'package:material_ui/material_ui.dart';

import '../../core/accra_time.dart';
import '../../domain/accra_cycle.dart';
import '../../domain/ledger_totals.dart';
import '../../domain/month_strip.dart';
import '../shared/month_strip.dart';
import '../shared/wally_sheet.dart';
import '../theme/wally_theme.dart';

/// The month at the top of All: its totals, or the picked day's figure in the
/// same place, buttons that step a day at a time, and the strip.
class ActivityMonthHeader extends StatelessWidget {
  const ActivityMonthHeader({
    super.key,
    required this.totals,
    required this.strip,
    required this.selectedDay,
    required this.nowUtc,
    required this.blur,
    required this.onPick,
    this.onPickEnd,
  });

  final PeriodTotals totals;
  final MonthStripData strip;
  final int? selectedDay;
  final DateTime nowUtc;
  final bool blur;
  final ValueChanged<int> onPick;
  final VoidCallback? onPickEnd;

  String _dayName(int index) =>
      AccraTime.formatDayHeader(strip.dayStartUtcMs(index), nowUtc: nowUtc);

  /// Why a day has no figure, so it never contradicts a payment listed on it.
  String _noFigure(int index) => strip.cashDays.contains(index)
      ? 'Already counted as cash'
      : strip.leftOutDays.contains(index)
      ? 'Left out of totals'
      : 'Nothing out';

  String _describe(int index) {
    if (strip.isToCome(index)) {
      return blur
          ? '${_dayName(index)}, amount hidden'
          : '${_dayName(index)}, ${spokenCedis(strip.dailyAllowance)} to spend';
    }
    final out = strip.outPesewas[index];
    if (out <= 0) {
      return '${_dayName(index)}, ${_noFigure(index).toLowerCase()}';
    }
    return blur
        ? '${_dayName(index)}, amount hidden'
        : '${_dayName(index)}, ${spokenCedis(out)} out';
  }

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final picked = selectedDay;
    // With nothing picked, the first press on Previous lands on today, or on
    // the last day of a past cycle.
    final previous = picked == null
        ? (strip.todayIndex >= 0
              ? strip.todayIndex
              : strip.outPesewas.length - 1)
        : picked - 1;

    Widget step({
      required Key key,
      required String tooltip,
      required IconData icon,
      required VoidCallback? onPressed,
    }) => IconButton(
      key: key,
      tooltip: tooltip,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      color: brand.primaryFill,
      onPressed: onPressed,
      icon: Icon(icon),
    );

    return Column(
      key: const ValueKey('activity_month_header'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
          child: Row(
            children: [
              Expanded(
                // Both are laid out, so picking a day never moves the strip.
                child: IndexedStack(
                  alignment: AlignmentDirectional.centerStart,
                  index: picked == null ? 0 : 1,
                  children: [
                    _MonthTotals(totals: totals, blur: blur),
                    _DayReading(
                      day: _dayName(picked ?? 0),
                      pesewas: picked == null
                          ? 0
                          : strip.isToCome(picked)
                          ? strip.dailyAllowance
                          : strip.outPesewas[picked],
                      suffix: picked != null && strip.isToCome(picked)
                          ? 'to spend'
                          : 'out',
                      noFigure: _noFigure(picked ?? 0),
                      blur: blur,
                    ),
                  ],
                ),
              ),
              step(
                key: const ValueKey('activity_previous_day'),
                tooltip: 'Previous day',
                icon: Icons.chevron_left,
                onPressed: previous < 0 ? null : () => onPick(previous),
              ),
              step(
                key: const ValueKey('activity_next_day'),
                tooltip: 'Next day',
                icon: Icons.chevron_right,
                onPressed: picked == null || picked >= strip.lastPickable
                    ? null
                    : () => onPick(picked + 1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: MonthStrip(
            key: const ValueKey('activity_month_strip'),
            data: strip,
            selected: picked,
            semanticsLabel: 'Money out, day by day',
            describeDay: _describe,
            onPick: onPick,
            onPickEnd: onPickEnd,
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}

/// Out leads; In and Fees share the line under it and move apart, never
/// breaking an amount, when they no longer fit (A11Y-5).
class _MonthTotals extends StatelessWidget {
  const _MonthTotals({required this.totals, required this.blur});

  final PeriodTotals totals;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return Column(
      key: const ValueKey('activity_month_totals'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LabelledAmount(
          label: 'Out',
          pesewas: totals.totalOutflow,
          blur: blur,
          style: theme.textTheme.titleMedium,
        ),
        Wrap(
          spacing: 12,
          children: [
            _LabelledAmount(
              label: 'In',
              pesewas: totals.moneyIn,
              showSign: true,
              blur: blur,
              style: theme.textTheme.titleSmall?.copyWith(
                color: semantic.positive,
              ),
            ),
            if (totals.fees > 0)
              _LabelledAmount(
                label: 'Fees',
                pesewas: totals.fees,
                blur: blur,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: semantic.warning,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _LabelledAmount extends StatelessWidget {
  const _LabelledAmount({
    required this.label,
    required this.pesewas,
    required this.blur,
    required this.style,
    this.showSign = false,
  });

  final String label;
  final int pesewas;
  final bool blur;
  final TextStyle? style;
  final bool showSign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              label,
              semanticsLabel: 'Money ${label.toLowerCase()}'.replaceFirst(
                'Money fees',
                'Fees',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WallyTheme.semanticOf(context).mutedText,
              ),
            ),
            const SizedBox(width: 4),
            WallyMoneyText(
              pesewas,
              blurred: blur,
              showSign: showSign,
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}

/// The picked day: which one, and the exact figure behind its bar (CHR-2).
class _DayReading extends StatelessWidget {
  const _DayReading({
    required this.day,
    required this.pesewas,
    required this.suffix,
    required this.noFigure,
    required this.blur,
  });

  final String day;
  final int pesewas;
  final String suffix;

  /// Shown when [pesewas] is 0.
  final String noFigure;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: WallyTheme.semanticOf(context).mutedText,
    );
    final figure = theme.textTheme.titleMedium;
    final lineHeight = MediaQuery.textScalerOf(context)
        .scale((figure?.fontSize ?? 16) * (figure?.height ?? 1.5));
    return MergeSemantics(
      key: const ValueKey('activity_day_reading'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(day, style: muted),
          // One line tall whatever it says, so the strip below holds still
          // while a finger moves along it.
          SizedBox(
            height: lineHeight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: pesewas <= 0
                  ? Text(noFigure, style: figure)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        WallyMoneyText(pesewas, blurred: blur, style: figure),
                        const SizedBox(width: 4),
                        Text(suffix, style: muted),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lists every cycle from this one back to the first with a payment in it,
/// and returns the offset picked (0 is the current cycle).
Future<int?> showCyclePickerSheet(
  BuildContext context, {
  required DateTime nowUtc,
  required int cycleStartDay,
  required int currentOffset,
  required int? earliestUtcMs,
}) {
  final cycles = <AccraCycleRange>[];
  do {
    cycles.add(AccraCycle.forOffset(nowUtc, cycleStartDay, -cycles.length));
  } while (earliestUtcMs != null &&
      cycles.last.range.startUtcMs > earliestUtcMs);

  return showWallySheet<int>(
    context: context,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WallySheetHeader(
            leading: WallySheetDismissButton(
              label: 'Cancel',
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
            title: cycleStartDay == 1 ? 'Choose a month' : 'Choose a cycle',
          ),
          const SizedBox(height: 8),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, cycle) in cycles.indexed)
                    _CycleRow(
                      key: ValueKey('cycle_option_$i'),
                      label: AccraCycle.formatTitle(
                        cycle,
                        cycleStartDay,
                        nowUtc: nowUtc,
                      ),
                      selected: -i == currentOffset,
                      onTap: () => Navigator.of(sheetContext).pop(-i),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _CycleRow extends StatelessWidget {
  const _CycleRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Material(
        color: selected ? brand.inset : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (selected) Icon(Icons.check, size: 20, color: brand.ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
