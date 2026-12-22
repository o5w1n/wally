import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/wally_sheet.dart';
import '../theme/wally_theme.dart';

/// `1st`, `2nd`, `23rd`.
String ordinalDay(int day) {
  final suffix = switch (day % 100) {
    11 || 12 || 13 => 'th',
    _ => switch (day % 10) {
      1 => 'st',
      2 => 'nd',
      3 => 'rd',
      _ => 'th',
    },
  };
  return '$day$suffix';
}

/// Opens a calendar of the days every month has and returns the one tapped.
Future<int?> showCycleDaySheet(
  BuildContext context, {
  required int selectedDay,
}) {
  return showWallySheet<int>(
    context: context,
    builder: (_) => _CycleDaySheet(selectedDay: selectedDay),
  );
}

class _CycleDaySheet extends StatelessWidget {
  const _CycleDaySheet({required this.selectedDay});

  static const int _daysPerRow = 7;
  static const int _rows = 4;

  final int selectedDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: WallySheetHeader(
              leading: WallySheetDismissButton(
                label: 'Cancel',
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: 'Start day',
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            // Narrower than the sheet's margin, so seven 48dp days fit a
            // 360dp phone.
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                for (var row = 0; row < _rows; row++)
                  Row(
                    children: [
                      for (var i = 1; i <= _daysPerRow; i++)
                        Expanded(
                          child: _DayCell(
                            key: ValueKey('cycle_day_${row * _daysPerRow + i}'),
                            day: row * _daysPerRow + i,
                            selected: row * _daysPerRow + i == selectedDay,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              "Your budget resets on this day each month. It stops at 28 "
              'because February does.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.mutedText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({super.key, required this.day, required this.selected});

  final int day;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: ordinalDay(day),
      child: Material(
        color: selected ? brand.primaryFill : Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(context).pop(day);
          },
          child: SizedBox(
            height: 48,
            child: Center(
              child: ExcludeSemantics(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$day',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? brand.onPrimaryFill : brand.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
