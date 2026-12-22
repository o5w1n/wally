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
import '../quick_log/quick_log_parts.dart';
import '../shared/category_picker_sheet.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_motion_widgets.dart';
import '../shared/wally_sheet.dart';
import '../theme/wally_theme.dart';

/// Opens the transaction detail, edit, and soft-delete sheet (FR-16, REV-1, REV-4).
Future<void> showTransactionDetailSheet(
  BuildContext context, {
  required TransactionWithCategory item,
}) {
  return showWallySheet<void>(
    context: context,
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
        _errorText = quickLogOverCashText(effectiveCashPool);
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      HapticFeedback.lightImpact();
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
          _errorText = quickLogOverCashText(e.availablePesewas);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Categories a transaction can be moved to: everything but the queue.
  List<Category> _selectable(List<Category> categories) =>
      categories.where((c) => c.id != DefaultCategoryIds.notSortedYet).toList();

  Future<Category?> _openPicker(List<Category> selectable, String currentId) {
    return showCategoryPickerSheet(
      context,
      title: 'Move category',
      categories: selectable,
      currentCategoryId: currentId,
      keyPrefix: 'detail_pick_category',
    );
  }

  Future<void> _pickCategoryForEdit(List<Category> categories) async {
    final selectable = _selectable(categories);
    if (selectable.isEmpty) return;
    final chosen = await _openPicker(selectable, _categoryId);
    if (chosen == null || !mounted) return;
    setState(() => _categoryId = chosen.id);
  }

  Future<void> _pickCategoryInViewMode(
    BuildContext context,
    Transaction txn,
    Category currentCat,
    List<Category> categories,
  ) async {
    if (_busy) return;
    final selectable = _selectable(categories);
    if (selectable.isEmpty) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(widget.parentContext);
    final chosen = await _openPicker(selectable, currentCat.id);
    if (chosen == null || chosen.id == currentCat.id || !mounted) return;

    setState(() => _busy = true);
    try {
      HapticFeedback.lightImpact();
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
      HapticFeedback.lightImpact();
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
      TxnSource.smsLive => 'MoMo message',
      TxnSource.smsBackfill => 'MoMo inbox scan',
      TxnSource.quickLog => 'Quick-log',
      TxnSource.manual => 'Manual entry',
    };
  }

  void _toggleEditing() {
    setState(() {
      if (_editing) _resetEdits();
      _editing = !_editing;
      _errorText = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final semantic = WallyTheme.semanticOf(context);
    final txn = widget.item.transaction;
    final categories =
        ref.watch(activeCategoriesStreamProvider).asData?.value ??
        const <Category>[];
    final poolRemaining =
        ref.watch(cashPoolRemainingProvider).asData?.value ?? 0;
    final effectiveCashPool = txn.drawFromCashPool
        ? poolRemaining + txn.amountPesewas
        : poolRemaining;

    // One way out at a time: Close in view mode, Cancel (which reverts) in
    // edit mode. Back, the scrim and a drag still ask before losing edits.
    final leading = _editing
        ? WallySheetDismissButton(
            key: const ValueKey('detail_edit_toggle_button'),
            label: 'Cancel',
            onPressed: _busy ? null : _toggleEditing,
          )
        : WallySheetDismissButton(
            key: const ValueKey('detail_close_button'),
            label: 'Close',
            onPressed: _close,
          );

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
          left: 16,
          right: 16,
          bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WallySheetHeader(
              leading: leading,
              title: _editing ? 'Edit transaction' : 'Transaction',
              trailing: _editing
                  ? null
                  : TextButton(
                      key: const ValueKey('detail_edit_toggle_button'),
                      onPressed: _busy ? null : _toggleEditing,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: EdgeInsets.zero,
                        alignment: AlignmentDirectional.centerEnd,
                      ),
                      child: const Text('Edit'),
                    ),
            ),
            Flexible(
              // While editing, the form swallows vertical drags so a stray
              // swipe on the fields cannot drag the sheet away with unsaved
              // edits.
              child: GestureDetector(
                onVerticalDragStart: _editing ? (_) {} : null,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      if (_editing)
                        _buildEditForm(categories, effectiveCashPool)
                      else
                        _buildView(categories),
                      // REV-4: delete stays apart from Save.
                      const SizedBox(height: 24),
                      Center(
                        child: TextButton.icon(
                          key: const ValueKey('detail_delete_button'),
                          onPressed: _busy ? null : _deleteTransaction,
                          style: TextButton.styleFrom(
                            foregroundColor: semantic.negative,
                            minimumSize: const Size(48, 48),
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(Icons.delete_outline, size: 20),
                          label: const Text('Delete transaction'),
                        ),
                      ),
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

  Widget _buildView(List<Category> categories) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final txn = widget.item.transaction;
    final cat = widget.item.category;
    final blur =
        ref.watch(appStateStreamProvider).asData?.value.balanceBlur ?? false;
    final nowUtc = ref.watch(clockProvider)();
    final isInflow = txn.direction == Direction.inflow;
    final fees = txn.feePesewas + txn.taxPesewas;
    final muted = semantic.mutedText;

    Widget icon(IconData data) => Icon(data, size: 22, color: muted);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Column(
            key: const ValueKey('detail_summary'),
            children: [
              CategoryDisc(category: cat, size: 52),
              const SizedBox(height: 12),
              Text(
                transactionTitle(widget.item),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: WallyMoneyText(
                  txn.amountPesewas,
                  blurred: blur,
                  showSign: isInflow,
                  smallPesewas: true,
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontSize: 34,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    color: isInflow ? semantic.positive : null,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AccraTime.formatRelativeDateTime(
                  txn.occurredAt,
                  nowUtc: nowUtc,
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        QuickLogRowGroup(
          children: [
            QuickLogCategoryRow(
              key: const ValueKey('detail_category_row'),
              category: cat,
              onTap: () {
                if (_busy) return;
                _pickCategoryInViewMode(context, txn, cat, categories);
              },
            ),
            if (fees > 0)
              QuickLogRow(
                leading: icon(Icons.receipt_long_outlined),
                label: blur ? 'GH₵ ••••' : Money.formatGhs(fees),
                subtitle: 'Fees and tax',
              ),
            if (txn.note?.trim().isNotEmpty == true)
              QuickLogRow(
                leading: icon(Icons.notes),
                label: txn.note!,
                subtitle: 'Note',
              ),
            if (txn.reference?.trim().isNotEmpty == true)
              QuickLogRow(
                leading: icon(Icons.tag),
                label: txn.reference!,
                subtitle: 'Reference',
              ),
            if (txn.drawFromCashPool)
              QuickLogRow(
                leading: icon(Icons.payments_outlined),
                label: 'Paid from cash on hand',
              ),
            QuickLogRow(
              leading: icon(
                txn.source == TxnSource.smsLive ||
                        txn.source == TxnSource.smsBackfill
                    ? Icons.sms_outlined
                    : Icons.edit_note,
              ),
              label: _sourceLabel(txn.source),
              subtitle: 'Source',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEditForm(List<Category> categories, int effectiveCashPool) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final txn = widget.item.transaction;
    final nowUtc = ref.watch(clockProvider)();

    final parsedAmount = Money.tryParsePesewas(_amountController.text.trim());
    final amountValid = parsedAmount != null && parsedAmount > 0;
    final exceedsCashPool =
        _drawFromCashPool &&
        _direction == Direction.outflow &&
        parsedAmount != null &&
        parsedAmount > effectiveCashPool;
    final canSave = amountValid && !exceedsCashPool;
    final selected =
        categories.where((c) => c.id == _categoryId).firstOrNull ??
        widget.item.category;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuickLogDirectionToggle(
          direction: _direction,
          onChanged: (direction) => setState(() {
            _direction = direction;
            if (direction == Direction.inflow) _drawFromCashPool = false;
          }),
        ),
        const SizedBox(height: 16),
        QuickLogAmountField(
          controller: _amountController,
          fieldKey: const ValueKey('detail_amount_field'),
          onChanged: () => setState(() => _errorText = null),
        ),
        const SizedBox(height: 16),
        QuickLogRowGroup(
          children: [
            QuickLogCategoryRow(
              key: const ValueKey('detail_category_edit_row'),
              category: selected,
              onTap: () => _pickCategoryForEdit(categories),
            ),
            Semantics(
              hint: 'Change date',
              child: QuickLogRow(
                key: const ValueKey('detail_date_row'),
                leading: Icon(
                  Icons.calendar_today_outlined,
                  size: 20,
                  color: semantic.mutedText,
                ),
                label: AccraTime.formatDayHeader(
                  _occurredAtUtcMs,
                  nowUtc: nowUtc,
                ),
                onTap: _pickDate,
              ),
            ),
            QuickLogNoteRow(
              controller: _noteController,
              fieldKey: const ValueKey('detail_note_field'),
            ),
            // A cash-out is the withdrawal itself, so it cannot be paid
            // from the cash pool it creates.
            if (_direction == Direction.outflow &&
                effectiveCashPool > 0 &&
                txn.type != TransactionType.cashOut)
              QuickLogCashRow(
                key: const ValueKey('detail_cash_row'),
                value: _drawFromCashPool,
                cashPoolRemaining: effectiveCashPool,
                onChanged: (value) => setState(() {
                  _drawFromCashPool = value;
                  _errorText = null;
                }),
              ),
          ],
        ),
        if (!amountValid) ...[
          const SizedBox(height: 12),
          Text(
            'Enter an amount above GH₵0.00',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
              color: semantic.mutedText,
            ),
          ),
        ] else if (exceedsCashPool)
          QuickLogError(quickLogOverCashText(effectiveCashPool))
        else if (_errorText != null)
          QuickLogError(_errorText!),
        const SizedBox(height: 24),
        WallyTactilePress(
          child: FilledButton(
            key: const ValueKey('detail_save_button'),
            onPressed: _busy || !canSave
                ? null
                : () => _saveEdits(effectiveCashPool),
            style: FilledButton.styleFrom(
              backgroundColor: brand.primaryFill,
              foregroundColor: brand.onPrimaryFill,
              shape: const StadiumBorder(),
              minimumSize: const Size.fromHeight(52),
            ),
            child: const Text('Save changes'),
          ),
        ),
      ],
    );
  }
}
