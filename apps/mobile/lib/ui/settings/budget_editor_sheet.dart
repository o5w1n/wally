import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../quick_log/amount_input_formatter.dart';
import '../theme/wally_theme.dart';

/// Opens the Budget & Cycle editor modal bottom sheet (FR-15, CUS-3).
Future<void> showBudgetEditorSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
    builder: (sheetContext) => _BudgetEditorSheetBody(parentContext: context),
  );
}

class _BudgetEditorSheetBody extends ConsumerStatefulWidget {
  const _BudgetEditorSheetBody({required this.parentContext});

  final BuildContext parentContext;

  @override
  ConsumerState<_BudgetEditorSheetBody> createState() =>
      _BudgetEditorSheetBodyState();
}

class _BudgetEditorSheetBodyState
    extends ConsumerState<_BudgetEditorSheetBody> {
  final _amountController = TextEditingController();
  int _cycleStartDay = 1;
  bool _saving = false;
  bool _hadBudget = false;

  @override
  void initState() {
    super.initState();
    final plan = ref.read(budgetPlanStreamProvider).asData?.value;
    if (plan != null) {
      _cycleStartDay = plan.cycleStartDay;
      if (plan.budgetPesewas != null) {
        _hadBudget = true;
        _amountController.text = Money.formatPlain(plan.budgetPesewas!);
      }
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final parsed = Money.tryParsePesewas(_amountController.text.trim());
    if (_saving || parsed == null || parsed <= 0) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(databaseProvider)
          .budgetPlanDao
          .updatePlan(cycleStartDay: _cycleStartDay, budgetPesewas: parsed);
      if (!mounted) return;
      Navigator.of(context).pop();
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.maybeOf(widget.parentContext)?.showSnackBar(
          SnackBar(
            content: Text('Saved ${Money.formatGhs(parsed)} monthly budget'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _clearBudget() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(databaseProvider)
          .budgetPlanDao
          .updatePlan(cycleStartDay: _cycleStartDay, clearBudget: true);
      if (!mounted) return;
      Navigator.of(context).pop();
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.maybeOf(widget.parentContext)?.showSnackBar(
          const SnackBar(content: Text('Monthly budget cleared')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final parsed = Money.tryParsePesewas(_amountController.text.trim());
    final canSave = parsed != null && parsed > 0;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Cancel'),
                ),
                const Spacer(),
                Text(
                  'Budget & Cycle',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                const SizedBox(width: 64),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('budget_editor_amount_field'),
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [AmountInputFormatter()],
              style: theme.textTheme.titleLarge?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: const InputDecoration(
                labelText: 'Monthly budget (GH₵)',
                prefixText: 'GH₵ ',
                hintText: '1500.00',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              key: const ValueKey('budget_editor_cycle_day_field'),
              // Lets long labels ellipsize instead of overflowing (A11Y-5).
              isExpanded: true,
              initialValue: _cycleStartDay,
              decoration: const InputDecoration(
                labelText: 'Cycle start day',
                helperText: 'Day of month your budget resets (1–28)',
                border: OutlineInputBorder(),
              ),
              items: List.generate(28, (i) => i + 1)
                  .map(
                    (day) => DropdownMenuItem<int>(
                      value: day,
                      child: Text(
                        day == 1
                            ? '1st of every month'
                            : 'Day $day of every month',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: _saving
                  ? null
                  : (val) {
                      if (val != null) {
                        setState(() => _cycleStartDay = val);
                      }
                    },
            ),
            if (!canSave) ...[
              const SizedBox(height: 8),
              Text(
                'Enter an amount above GH₵0.00',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: semantic.mutedText,
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: const ValueKey('budget_editor_save_button'),
              onPressed: _saving || !canSave ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(
                canSave
                    ? 'Save ${Money.formatGhs(parsed)} budget'
                    : 'Save budget',
              ),
            ),
            if (_hadBudget) ...[
              const SizedBox(height: 10),
              TextButton(
                key: const ValueKey('budget_editor_clear_button'),
                onPressed: _saving ? null : _clearBudget,
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Remove monthly budget'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
