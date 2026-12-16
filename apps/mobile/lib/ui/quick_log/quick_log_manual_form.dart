import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../shared/wally_motion_widgets.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';
import 'amount_input_formatter.dart';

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
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final amountFontSize = largeText ? 28.0 : 36.0;
    final prefixFontSize = largeText ? 18.0 : 22.0;
    final manualDateLabel = AccraTime.formatDayHeader(
      occurredAtUtcMs,
      nowUtc: nowUtc,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<Direction>(
          segments: const [
            ButtonSegment<Direction>(
              value: Direction.outflow,
              label: Text('Expense'),
            ),
            ButtonSegment<Direction>(
              value: Direction.inflow,
              label: Text('Income'),
            ),
          ],
          selected: {direction},
          onSelectionChanged: (selection) {
            HapticFeedback.selectionClick();
            onDirectionChanged(selection.first);
          },
        ),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('manual_amount_field'),
          controller: amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [AmountInputFormatter()],
          style: theme.textTheme.displaySmall?.copyWith(
            fontSize: amountFontSize,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            labelText: 'Amount (GH₵)',
            floatingLabelBehavior: FloatingLabelBehavior.always,
            labelStyle: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
            ),
            floatingLabelStyle: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
            ),
            prefixText: 'GH₵ ',
            prefixStyle: theme.textTheme.titleLarge?.copyWith(
              fontSize: prefixFontSize,
              fontWeight: FontWeight.w600,
              color: semantic.mutedText,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            hintText: '0.00',
            hintStyle: theme.textTheme.displaySmall?.copyWith(
              fontSize: amountFontSize,
              fontWeight: FontWeight.w600,
              color: semantic.mutedText,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            border: const UnderlineInputBorder(),
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
          ),
          onChanged: (_) => onAmountChanged(),
        ),
        const SizedBox(height: 14),
        if (hasCategories) ...[
          Text(
            'Category',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.mutedText,
              fontWeight: FontWeight.w600,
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
                    avatar: Icon(
                      categoryIconData(c.icon),
                      size: 18,
                      color: c.id == selectedCategoryId
                          ? colors.onSecondaryContainer
                          : CategoryColors.resolveIconColor(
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
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            hint: 'Change date',
            child: OutlinedButton.icon(
              key: const ValueKey('manual_date_pill'),
              onPressed: onPickDate,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(manualDateLabel),
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('manual_note_field'),
          controller: noteController,
          decoration: const InputDecoration(
            labelText: 'Note',
            border: OutlineInputBorder(),
          ),
        ),
        if (direction == Direction.outflow && cashPoolRemaining > 0) ...[
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            key: const ValueKey('manual_cash_pool_switch'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Paid from cash I withdrew'),
            subtitle: Text(
              'Cash pool available: ${Money.formatGhs(cashPoolRemaining)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.mutedText,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            value: drawFromCashPool,
            onChanged: (val) {
              HapticFeedback.selectionClick();
              onDrawFromCashPoolChanged(val);
            },
          ),
        ],
        if (!manualAmountValid) ...[
          const SizedBox(height: 8),
          Text(
            'Enter an amount above GH₵0.00',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
              color: semantic.mutedText,
            ),
          ),
        ] else if (manualExceedsPool) ...[
          const SizedBox(height: 8),
          Text(
            'Amount exceeds Cash pool (${Money.formatGhs(cashPoolRemaining)})',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.negative,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ] else if (errorText != null) ...[
          const SizedBox(height: 8),
          Text(
            errorText!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.negative,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
        const SizedBox(height: 16),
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
              minimumSize: const Size.fromHeight(50),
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
    );
  }
}
