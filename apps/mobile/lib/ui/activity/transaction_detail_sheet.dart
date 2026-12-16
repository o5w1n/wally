import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/transaction_mutation_service.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../quick_log/amount_input_formatter.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';

/// Opens the transaction detail, edit, and soft-delete sheet (FR-16, REV-1, REV-4).
Future<void> showTransactionDetailSheet(
  BuildContext context, {
  required TransactionWithCategory item,
}) {
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
    builder: (sheetContext) =>
        _TransactionDetailSheetBody(item: item, parentContext: context),
  );
}

class _TransactionDetailSheetBody extends ConsumerStatefulWidget {
  const _TransactionDetailSheetBody({
    required this.item,
    required this.parentContext,
  });

  final TransactionWithCategory item;
  final BuildContext parentContext;

  @override
  ConsumerState<_TransactionDetailSheetBody> createState() =>
      _TransactionDetailSheetBodyState();
}

class _TransactionDetailSheetBodyState
    extends ConsumerState<_TransactionDetailSheetBody> {
  bool _editing = false;
  bool _busy = false;
  late TextEditingController _amountController;
  late TextEditingController _noteController;
  late Direction _direction;
  late String _categoryId;
  late int _occurredAtUtcMs;
  late bool _drawFromCashPool;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final txn = widget.item.transaction;
    _amountController = TextEditingController(
      text: Money.formatPlain(txn.amountPesewas),
    );
    _noteController = TextEditingController(text: txn.note ?? '');
    _resetEdits();
    // Rebuild on every keystroke so PopScope.canPop tracks the dirty state.
    _amountController.addListener(_onFieldChanged);
    _noteController.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  /// Puts every edit field back to the stored transaction.
  void _resetEdits() {
    final txn = widget.item.transaction;
    _amountController.text = Money.formatPlain(txn.amountPesewas);
    _noteController.text = txn.note ?? '';
    _direction = txn.direction;
    _categoryId = txn.categoryId;
    _occurredAtUtcMs = txn.occurredAt;
    _drawFromCashPool = txn.drawFromCashPool;
    _errorText = null;
  }

  bool get _isDirty {
    final txn = widget.item.transaction;
    return _editing &&
        (Money.tryParsePesewas(_amountController.text.trim()) !=
                txn.amountPesewas ||
            _noteController.text != (txn.note ?? '') ||
            _direction != txn.direction ||
            _categoryId != txn.categoryId ||
            _occurredAtUtcMs != txn.occurredAt ||
            _drawFromCashPool != txn.drawFromCashPool);
  }

  /// Closes the sheet, asking first when edits would be lost.
  Future<void> _close() async {
    final navigator = Navigator.of(context);
    if (!_isDirty) {
      navigator.pop();
      return;
    }
    if (!await _confirmDiscard() || !mounted) return;
    _discardAndPop(navigator);
  }

  /// Drops the edits, then pops once [PopScope] has rebuilt with
  /// `canPop: true`; popping in the same frame would re-trigger the guard.
  void _discardAndPop(NavigatorState navigator) {
    setState(() {
      _resetEdits();
      _editing = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => navigator.pop());
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text(
          'Your edits to this transaction will not be saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            key: const ValueKey('detail_discard_confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final current = DateTime.fromMillisecondsSinceEpoch(
      _occurredAtUtcMs,
      isUtc: true,
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.utc(2020, 1, 1),
      lastDate: DateTime.utc(2035, 12, 31),
    );
    if (picked == null || !mounted) return;
    final updated = DateTime.utc(
      picked.year,
      picked.month,
      picked.day,
      current.hour,
      current.minute,
    );
    setState(() {
      _occurredAtUtcMs = updated.millisecondsSinceEpoch;
    });
  }

  Future<void> _saveEdits(int effectiveCashPool) async {
    if (_busy) return;
    final amountPesewas = Money.tryParsePesewas(_amountController.text.trim());
    if (amountPesewas == null || amountPesewas <= 0) {
      setState(() {
        _errorText = 'Enter an amount above GH₵0.00';
      });
      return;
    }
    if (_drawFromCashPool &&
        _direction == Direction.outflow &&
        amountPesewas > effectiveCashPool) {
      setState(() {
        _errorText =
            'Amount exceeds Cash pool (${Money.formatGhs(effectiveCashPool)})';
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      HapticFeedback.selectionClick();
      await ref
          .read(transactionMutationServiceProvider)
          .updateTransaction(
            id: widget.item.transaction.id,
            amountPesewas: amountPesewas,
            direction: _direction,
            categoryId: _categoryId,
            occurredAtUtcMs: _occurredAtUtcMs,
            note: _noteController.text,
            drawFromCashPool:
                _direction == Direction.outflow && _drawFromCashPool,
          );
      if (!mounted) return;
      // Saved: leaving edit mode keeps the pop from reading as a lost edit.
      _editing = false;
      Navigator.of(context).pop();
      if (widget.parentContext.mounted) {
        ScaffoldMessenger.maybeOf(widget.parentContext)
            ?.showSnackBar(const SnackBar(content: Text('Saved changes')));
      }
    } on InsufficientCashPoolException catch (e) {
      if (mounted) {
        setState(() {
          _errorText =
              'Amount exceeds Cash pool (${Money.formatGhs(e.availablePesewas)})';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickCategoryInViewMode(
    BuildContext context,
    Transaction txn,
    Category currentCat,
    List<Category> categories,
  ) async {
    if (_busy) return;
    final selectable = categories
        .where((c) => c.id != DefaultCategoryIds.notSortedYet)
        .toList();
    if (selectable.isEmpty) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(widget.parentContext);
    final chosen = await showModalBottomSheet<Category>(
      useRootNavigator: true,
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
      builder: (_) => _QuickCategoryPickerSheet(
        categories: selectable,
        currentCategoryId: currentCat.id,
      ),
    );
    if (chosen == null || chosen.id == currentCat.id || !mounted) return;

    setState(() => _busy = true);
    try {
      HapticFeedback.selectionClick();
      final sortService = ref.read(sortServiceProvider);
      final token = await sortService.sort(txn.id, chosen.id);
      if (!mounted) return;
      navigator.pop();
      showWallyUndoSnackBarWithMessenger(
        messenger,
        message: 'Moved to ${chosen.name}',
        onUndo: () => sortService.undo(token),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteTransaction() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      HapticFeedback.selectionClick();
      final sortService = ref.read(sortServiceProvider);
      final messenger = ScaffoldMessenger.maybeOf(context);
      final token = await sortService.softDelete(widget.item.transaction.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      showWallyUndoSnackBarWithMessenger(
        messenger,
        message: 'Deleted transaction',
        onUndo: () => sortService.undo(token),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _sourceLabel(TxnSource source) {
    return switch (source) {
      TxnSource.smsLive => 'MoMo SMS (live)',
      TxnSource.smsBackfill => 'MoMo SMS (inbox)',
      TxnSource.quickLog => 'Quick-log',
      TxnSource.manual => 'Manual entry',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);
    final txn = widget.item.transaction;
    final cat = widget.item.category;
    final categories =
        ref.watch(activeCategoriesStreamProvider).asData?.value ??
        const <Category>[];
    final poolRemaining =
        ref.watch(cashPoolRemainingProvider).asData?.value ?? 0;
    final effectiveCashPool = txn.drawFromCashPool
        ? poolRemaining + txn.amountPesewas
        : poolRemaining;
    final blur =
        ref.watch(appStateStreamProvider).asData?.value.balanceBlur ?? false;

    final parsedAmount = Money.tryParsePesewas(_amountController.text.trim());
    final amountValid = parsedAmount != null && parsedAmount > 0;
    final exceedsCashPool =
        _drawFromCashPool &&
        _direction == Direction.outflow &&
        parsedAmount != null &&
        parsedAmount > effectiveCashPool;
    final canSave = amountValid && !exceedsCashPool;

    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          // A drag on the handle pops the route directly and cannot be
          // stopped, so the loss is at least never silent.
          if (_isDirty && widget.parentContext.mounted) {
            ScaffoldMessenger.maybeOf(
              widget.parentContext,
            )?.showSnackBar(const SnackBar(content: Text('Changes not saved')));
          }
          return;
        }
        final navigator = Navigator.of(context);
        if (!await _confirmDiscard() || !mounted) return;
        _discardAndPop(navigator);
      },
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        // While editing, the form swallows vertical drags so a stray swipe
        // on the fields cannot drag the sheet away with unsaved edits.
        child: GestureDetector(
          onVerticalDragStart: _editing ? (_) {} : null,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    TextButton(
                      key: const ValueKey('detail_close_button'),
                      onPressed: _close,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      child: const Text('Close'),
                    ),
                    const Spacer(),
                    Text(
                      _editing ? 'Edit transaction' : 'Transaction',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      key: const ValueKey('detail_edit_toggle_button'),
                      // In edit mode this is an explicit Cancel that reverts the
                      // fields; only "Save changes" writes. It used to read "Done"
                      // and silently dropped the edits.
                      onPressed: _busy
                          ? null
                          : () {
                              setState(() {
                                if (_editing) _resetEdits();
                                _editing = !_editing;
                                _errorText = null;
                              });
                            },
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      child: Text(_editing ? 'Cancel' : 'Edit'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!_editing) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: CategoryColors.resolveFill(
                              cat.colorHex,
                              theme.brightness,
                            ).withValues(alpha: 0.14),
                            child: Icon(
                              categoryIconData(cat.icon),
                              color: CategoryColors.resolveIconColor(
                                cat.colorHex,
                                colors.surface,
                                theme.brightness,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  txn.counterpartyName?.trim().isNotEmpty ==
                                          true
                                      ? txn.counterpartyName!
                                      : (txn.note?.trim().isNotEmpty == true
                                            ? txn.note!
                                            : cat.name),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  cat.name,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: semantic.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          WallyMoneyText(
                            txn.direction == Direction.inflow
                                ? txn.amountPesewas
                                : -txn.amountPesewas,
                            blurred: blur,
                            showSign: true,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: txn.direction == Direction.inflow
                                  ? semantic.positive
                                  : colors.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(height: 1),
                      InkWell(
                        key: const ValueKey('detail_category_row'),
                        onTap: _busy
                            ? null
                            : () => _pickCategoryInViewMode(
                                context,
                                txn,
                                cat,
                                categories,
                              ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 112,
                                  child: Text(
                                    'Category',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: semantic.mutedText,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    cat.name,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  size: 20,
                                  color: semantic.mutedText,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      const SizedBox(height: 4),
                      _DetailRow(
                        label: 'Time (Accra)',
                        value: AccraTime.formatDateTime(txn.occurredAt),
                      ),
                      if (txn.feePesewas + txn.taxPesewas > 0)
                        _DetailRow(
                          label: 'Fees & tax',
                          value: blur
                              ? 'GH₵ ••••'
                              : Money.formatGhs(
                                  txn.feePesewas + txn.taxPesewas,
                                ),
                        ),
                      if (txn.reference?.trim().isNotEmpty == true)
                        _DetailRow(label: 'Reference', value: txn.reference!),
                      if (txn.note?.trim().isNotEmpty == true)
                        _DetailRow(label: 'Note', value: txn.note!),
                      if (txn.drawFromCashPool)
                        const _DetailRow(
                          label: 'Funding',
                          value: 'Paid from cash you withdrew',
                        ),
                      _DetailRow(
                        label: 'Source',
                        value: _sourceLabel(txn.source),
                      ),
                    ],
                  ),
                ] else ...[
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
                    selected: {_direction},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _direction = selection.first;
                        if (_direction == Direction.inflow) {
                          _drawFromCashPool = false;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    key: const ValueKey('detail_amount_field'),
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [AmountInputFormatter()],
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: InputDecoration(
                      labelText: 'Amount (GH₵)',
                      prefixText: 'GH₵ ',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onChanged: (_) => setState(() => _errorText = null),
                  ),
                  const SizedBox(height: 14),
                  if (categories.isNotEmpty)
                    DropdownButtonFormField<String>(
                      key: const ValueKey('detail_category_dropdown'),
                      // Lets long labels ellipsize instead of overflowing (A11Y-5).
                      isExpanded: true,
                      initialValue: categories.any((c) => c.id == _categoryId)
                          ? _categoryId
                          : DefaultCategoryIds.notSortedYet,
                      decoration: InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      items: categories
                          .map(
                            (c) => DropdownMenuItem<String>(
                              value: c.id,
                              child: Text(c.name),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _categoryId = value);
                        }
                      },
                    ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      minimumSize: const Size.fromHeight(48),
                      alignment: Alignment.centerLeft,
                    ),
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(
                      'Date: ${AccraTime.formatShortDate(_occurredAtUtcMs)}',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    key: const ValueKey('detail_note_field'),
                    controller: _noteController,
                    decoration: InputDecoration(
                      labelText: 'Note',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  // A cash-out is the withdrawal itself, so it cannot be paid
                  // from the cash pool it creates.
                  if (_direction == Direction.outflow &&
                      effectiveCashPool > 0 &&
                      txn.type != TransactionType.cashOut) ...[
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Paid from cash I withdrew'),
                      subtitle: Text(
                        'Cash pool available: ${Money.formatGhs(effectiveCashPool)}',
                      ),
                      value: _drawFromCashPool,
                      onChanged: (value) {
                        setState(() {
                          _drawFromCashPool = value;
                          _errorText = null;
                        });
                      },
                    ),
                  ],
                  if (!amountValid) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Enter an amount above GH₵0.00',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: semantic.mutedText,
                      ),
                    ),
                  ] else if (exceedsCashPool) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Amount exceeds Cash pool (${Money.formatGhs(effectiveCashPool)})',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.negative,
                      ),
                    ),
                  ] else if (_errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _errorText!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.negative,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const ValueKey('detail_save_button'),
                    onPressed: _busy || !canSave
                        ? null
                        : () => _saveEdits(effectiveCashPool),
                    style: FilledButton.styleFrom(
                      shape: const StadiumBorder(),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Save changes'),
                  ),
                ],
                // REV-4: delete stays separated from Save.
                const SizedBox(height: 28),
                const Divider(),
                const SizedBox(height: 12),
                TextButton.icon(
                  key: const ValueKey('detail_delete_button'),
                  onPressed: _busy ? null : _deleteTransaction,
                  style: TextButton.styleFrom(
                    foregroundColor: semantic.negative,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete transaction'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.mutedText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickCategoryPickerSheet extends StatelessWidget {
  const _QuickCategoryPickerSheet({
    required this.categories,
    required this.currentCategoryId,
  });

  final List<Category> categories;
  final String currentCategoryId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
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
                  'Move category',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                const SizedBox(width: 64),
              ],
            ),
            const SizedBox(height: 8),
            for (final c in categories)
              InkWell(
                key: ValueKey('detail_pick_category_${c.slug}'),
                onTap: () => Navigator.of(context).pop(c),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: CategoryColors.resolveFill(
                            c.colorHex,
                            theme.brightness,
                          ).withValues(alpha: 0.14),
                          child: Icon(
                            categoryIconData(c.icon),
                            size: 20,
                            color: CategoryColors.resolveIconColor(
                              c.colorHex,
                              colors.surface,
                              theme.brightness,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            c.name,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: c.id == currentCategoryId
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (c.id == currentCategoryId)
                          Icon(Icons.check, color: colors.primary, size: 20),
                      ],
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
