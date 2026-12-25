import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/wally_database.dart';
import '../../domain/accra_cycle.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../theme/wally_theme.dart';
import 'wally_sheet.dart';

/// Keeps a title row the same height whether or not it can be tapped.
class MonthTitleBox extends StatelessWidget {
  const MonthTitleBox({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        child: child,
      ),
    );
  }
}

/// The month on show. Tap it to pick another.
class MonthTitle extends StatelessWidget {
  const MonthTitle({
    super.key,
    required this.title,
    required this.onTap,
    this.spokenTitle,
  });

  final String title;
  final VoidCallback onTap;

  /// What TalkBack says in place of [title].
  final String? spokenTitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      button: true,
      label: spokenTitle ?? title,
      hint: 'Change month',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: MonthTitleBox(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.expand_more, color: theme.colorScheme.onSurface),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lists every cycle from this one back to the first with a payment in it,
/// and returns the offset picked (0 is the current cycle).
Future<int?> showCyclePickerSheet(
  BuildContext context,
  WidgetRef ref, {
  required int currentOffset,
}) {
  final nowUtc = ref.read(clockProvider)();
  final cycleStartDay =
      ref.read(budgetPlanStreamProvider).asData?.value.cycleStartDay ?? 1;
  final rows =
      ref.read(transactionsStreamProvider).asData?.value ??
      const <TransactionWithCategory>[];
  final earliestUtcMs = rows.isEmpty
      ? null
      : rows
            .map((row) => row.transaction.occurredAt)
            .reduce((a, b) => a < b ? a : b);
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
