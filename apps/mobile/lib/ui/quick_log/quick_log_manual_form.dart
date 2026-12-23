import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/default_categories.dart';
import '../../data/db/wally_database.dart';
import '../shared/wally_motion_widgets.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';
import 'quick_log_parts.dart';

/// Manual expense/income form inside [QuickLogSheet].
class QuickLogManualForm extends StatelessWidget {
  const QuickLogManualForm({
    super.key,
    required this.amountController,
    required this.noteController,
    required this.direction,
    required this.selectedCategoryId,
    required this.quickCategories,
    required this.hasCategories,
    required this.occurredAtUtcMs,
    required this.nowUtc,
    required this.cashPoolRemaining,
    required this.drawFromCashPool,
    required this.busy,
    required this.errorText,
    required this.onDirectionChanged,
    required this.onAmountChanged,
    required this.onCategorySelected,
    required this.onOpenAllCategories,
    required this.onPickDate,
    required this.onDrawFromCashPoolChanged,
    required this.onSave,
    required this.header,
    this.modeToggle,
  });

  final TextEditingController amountController;
  final TextEditingController noteController;
  final Direction direction;
  final String selectedCategoryId;
  final List<Category> quickCategories;
  final bool hasCategories;
  final int occurredAtUtcMs;
  final DateTime nowUtc;
  final int cashPoolRemaining;
  final bool drawFromCashPool;
  final bool busy;
  final String? errorText;
  final ValueChanged<Direction> onDirectionChanged;
  final VoidCallback onAmountChanged;
  final ValueChanged<String> onCategorySelected;
  final VoidCallback onOpenAllCategories;
  final VoidCallback onPickDate;
  final ValueChanged<bool> onDrawFromCashPoolChanged;
  final ValueChanged<int> onSave;
  final Widget header;

  /// Null when the form is the only way in.
  final Widget? modeToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final colors = theme.colorScheme;

    final manualParsedAmount = Money.tryParsePesewas(
      amountController.text.trim(),
    );
    final manualAmountValid =
        manualParsedAmount != null && manualParsedAmount > 0;
    final manualExceedsPool =
        drawFromCashPool &&
        direction == Direction.outflow &&
        manualParsedAmount != null &&
        manualParsedAmount > cashPoolRemaining;
    final manualCanSave = manualAmountValid && !manualExceedsPool;
    final manualDateLabel = AccraTime.formatDayHeader(
      occurredAtUtcMs,
      nowUtc: nowUtc,
    );

    return QuickLogPinnedLayout(
      footer: [
        if (!manualAmountValid) ...[
          const SizedBox(height: 12),
          Text(
            'Enter an amount above GH₵0.00',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
              color: semantic.mutedText,
            ),
          ),
        ] else if (manualExceedsPool)
          QuickLogError(quickLogOverCashText(cashPoolRemaining))
        else if (errorText != null)
          QuickLogError(errorText!),
        const SizedBox(height: 12),
        WallyTactilePress(
          child: FilledButton(
            key: const ValueKey('manual_save_button'),
            onPressed: busy || !manualCanSave
                ? null
                : () => onSave(manualParsedAmount),
            style: FilledButton.styleFrom(
              backgroundColor: brand.primaryFill,
              foregroundColor: brand.onPrimaryFill,
              shape: const StadiumBorder(),
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(
              manualCanSave
                  ? 'Save ${Money.formatGhs(manualParsedAmount)} '
                        '${direction == Direction.outflow ? 'expense' : 'income'}'
                  : 'Save ${direction == Direction.outflow ? 'expense' : 'income'}',
              style: const TextStyle(
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
      children: [
        header,
        const SizedBox(height: 8),
        QuickLogDirectionToggle(
          direction: direction,
          onChanged: onDirectionChanged,
        ),
        const SizedBox(height: 16),
        QuickLogAmountField(
          controller: amountController,
          fieldKey: const ValueKey('manual_amount_field'),
          onChanged: onAmountChanged,
        ),
        const SizedBox(height: 16),
        if (hasCategories) ...[
          Text(
            'Category',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (selectedCategoryId == DefaultCategoryIds.notSortedYet)
            Text(
              'Pick one now, or leave it in To sort',
              key: const ValueKey('manual_category_later'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.mutedText,
              ),
            ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            key: const ValueKey('manual_category_strip'),
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in quickCategories) ...[
                  ChoiceChip(
                    key: ValueKey('manual_cat_chip_${c.slug}'),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    // The tick takes the icon's place; drawn together they
                    // overlap and neither can be read.
                    avatar: c.id == selectedCategoryId
                        ? null
                        : Icon(
                            categoryIconData(c.icon),
                            size: 18,
                            color: CategoryColors.resolveIconColor(
                              c.colorHex,
                              colors.surface,
                              theme.brightness,
                            ),
                          ),
                    label: Text(c.name),
                    selected: c.id == selectedCategoryId,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      onCategorySelected(c.id);
                    },
                  ),
                  const SizedBox(width: 8),
                ],
                ActionChip(
                  key: const ValueKey('manual_cat_all_button'),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  avatar: Icon(
                    Icons.grid_view_outlined,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  label: const Text('All'),
                  onPressed: onOpenAllCategories,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        QuickLogRowGroup(
          children: [
            Semantics(
              hint: 'Change date',
              child: QuickLogRow(
                key: const ValueKey('manual_date_pill'),
                leading: Icon(
                  Icons.calendar_today_outlined,
                  size: 20,
                  color: semantic.mutedText,
                ),
                label: manualDateLabel,
                onTap: onPickDate,
              ),
            ),
            QuickLogNoteRow(
              controller: noteController,
              fieldKey: const ValueKey('manual_note_field'),
            ),
            if (direction == Direction.outflow && cashPoolRemaining > 0)
              QuickLogCashRow(
                key: const ValueKey('manual_cash_pool_switch'),
                value: drawFromCashPool,
                cashPoolRemaining: cashPoolRemaining,
                onChanged: onDrawFromCashPoolChanged,
              ),
          ],
        ),
        if (modeToggle case final toggle?) ...[
          const SizedBox(height: 12),
          toggle,
        ],
      ],
    );
  }
}
