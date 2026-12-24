import 'package:material_ui/material_ui.dart';

import '../../core/accra_time.dart';
import '../../domain/month_strip.dart';
import '../theme/wally_theme.dart';
import 'month_strip.dart';

/// The month strip with a line above it for the day being read, and buttons
/// that step a day at a time.
class MonthDayPicker extends StatelessWidget {
  const MonthDayPicker({
    super.key,
    required this.keyPrefix,
    required this.strip,
    required this.selectedDay,
    required this.atRest,
    this.restingDay,
    required this.nowUtc,
    required this.blur,
    required this.onPick,
    this.onPickEnd,
  });

  /// Tells the two screens that use it apart in tests.
  final String keyPrefix;
  final MonthStripData strip;
  final int? selectedDay;

  /// Shown above the strip while no day is.
  final Widget atRest;

  /// The day to read out before one is picked, in place of [atRest].
  final int? restingDay;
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
    final picked = selectedDay ?? restingDay;
    // With no day showing, the first press on Previous lands on today, or on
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
      key: ValueKey('${keyPrefix}_month_header'),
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
                    atRest,
                    _DayReading(
                      key: ValueKey('${keyPrefix}_day_reading'),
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
                key: ValueKey('${keyPrefix}_previous_day'),
                tooltip: 'Previous day',
                icon: Icons.chevron_left,
                onPressed: previous < 0 ? null : () => onPick(previous),
              ),
              step(
                key: ValueKey('${keyPrefix}_next_day'),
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
            key: ValueKey('${keyPrefix}_month_strip'),
            data: strip,
            selected: selectedDay,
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

/// The picked day: which one, and the exact figure behind its bar (CHR-2).
class _DayReading extends StatelessWidget {
  const _DayReading({
    super.key,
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
