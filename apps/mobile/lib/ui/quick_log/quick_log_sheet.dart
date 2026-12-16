import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/transaction_mutation_service.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/wally_motion_widgets.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';
import 'quick_log_category_picker.dart';
import 'quick_log_manual_form.dart';

/// Opens the text-first Quick-log & Manual entry bottom sheet (FR-13, FR-14, ERR-1..5).
Future<void> showQuickLogSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
    builder: (sheetContext) => _QuickLogSheetBody(parentContext: context),
  );
}

class _QuickLogSheetBody extends ConsumerStatefulWidget {
  const _QuickLogSheetBody({required this.parentContext});

  final BuildContext parentContext;

  @override
  ConsumerState<_QuickLogSheetBody> createState() => _QuickLogSheetBodyState();
}

class _QuickLogSheetBodyState extends ConsumerState<_QuickLogSheetBody> {
  late final TextEditingController _quickTextController;
  final TextEditingController _manualAmountController = TextEditingController();
  final TextEditingController _manualNoteController = TextEditingController();

  bool _manualMode = false;
  bool _busy = false;
  String? _overrideCategoryId;
  bool? _overrideDrawFromCashPool;
  Direction _manualDirection = Direction.outflow;
  String _manualCategoryId = DefaultCategoryIds.foodMarket;
  late int _manualOccurredAtUtcMs;
  bool _manualDrawFromCashPool = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final savedDraft = ref.read(quickLogDraftSessionProvider);
    _quickTextController = TextEditingController(text: savedDraft);
    _manualOccurredAtUtcMs = ref.read(clockProvider)().millisecondsSinceEpoch;
  }

  @override
  void dispose() {
    _quickTextController.dispose();
    _manualAmountController.dispose();
    _manualNoteController.dispose();
    super.dispose();
  }

  Map<String, String> _ruleSlugMap(
    List<Category> categories,
    List<CategoryRule> rules,
  ) {
    final idToSlug = {for (final c in categories) c.id: c.slug};
    final result = <String, String>{};
    for (final rule in rules) {
      if (rule.matchField != MatchField.counterpartyName) continue;
      final slug = idToSlug[rule.categoryId];
      if (slug != null) {
        result[rule.matchValue] = slug;
      }
    }
    return result;
  }

  String _resolveCategoryId(QuickLogDraft draft, List<Category> categories) {
    if (_overrideCategoryId != null &&
        categories.any((c) => c.id == _overrideCategoryId)) {
      return _overrideCategoryId!;
    }
    final slug = draft.categorySlug;
    if (slug != null) {
      for (final c in categories) {
        if (c.slug == slug) return c.id;
      }
    }
    if (draft.direction == Direction.inflow) {
      return DefaultCategoryIds.income;
    }
    return DefaultCategoryIds.foodMarket;
  }

  void _switchToManual({
    required QuickLogDraft? draft,
    required List<Category> categories,
  }) {
    final typed = _quickTextController.text.trim();
    if (_manualNoteController.text.trim().isEmpty && typed.isNotEmpty) {
      _manualNoteController.text = typed;
    }
    if (draft != null) {
      if (_manualAmountController.text.trim().isEmpty &&
          draft.amountPesewas != null &&
          draft.amountPesewas! > 0) {
        _manualAmountController.text = Money.formatPlain(draft.amountPesewas!);
      }
      _manualDirection = draft.direction;
      _manualCategoryId = _resolveCategoryId(draft, categories);
      _manualDrawFromCashPool =
          draft.direction == Direction.outflow && draft.drawFromCashPool;
    }
    setState(() {
      _manualMode = true;
      _errorText = null;
    });
  }

  Future<Category?> _pickCategory(
    List<Category> categories,
    String currentCategoryId,
  ) async {
    final selectable = categories
        .where((c) => c.id != DefaultCategoryIds.notSortedYet)
        .toList();
    if (selectable.isEmpty) return null;
    return showModalBottomSheet<Category>(
      useRootNavigator: true,
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
      builder: (_) => QuickLogCategoryPickerSheet(
        categories: selectable,
        currentCategoryId: currentCategoryId,
      ),
    );
  }

  List<Category> _quickManualCategories(List<Category> selectable) {
    final ordered = <Category>[
      if (_manualDirection == Direction.inflow) ...[
        ...selectable.where((c) => c.id == DefaultCategoryIds.income),
        ...selectable.where((c) => c.id != DefaultCategoryIds.income),
      ] else ...[
        ...selectable.where((c) => c.id != DefaultCategoryIds.income),
        ...selectable.where((c) => c.id == DefaultCategoryIds.income),
      ],
    ];
    final quick = ordered.take(5).toList();
    final active = selectable
        .where((c) => c.id == _manualCategoryId)
        .firstOrNull;
    if (active != null && !quick.any((c) => c.id == active.id)) {
      return [active, ...quick.take(4)];
    }
    return quick;
  }

  Future<void> _pickManualDate() async {
    final current = DateTime.fromMillisecondsSinceEpoch(
      _manualOccurredAtUtcMs,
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
      _manualOccurredAtUtcMs = updated.millisecondsSinceEpoch;
    });
  }

  Future<void> _saveTransaction({
    required int amountPesewas,
    required Direction direction,
    required String categoryId,
    required int occurredAtUtcMs,
    required String note,
    required bool drawFromCashPool,
    required TxnSource source,
    required int cashPoolRemaining,
  }) async {
    if (_busy) return;
    if (drawFromCashPool &&
        direction == Direction.outflow &&
        amountPesewas > cashPoolRemaining) {
      setState(() {
        _errorText =
            'Amount exceeds Cash pool (${Money.formatGhs(cashPoolRemaining)})';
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
          .createManualOrQuickLog(
            amountPesewas: amountPesewas,
            direction: direction,
            categoryId: categoryId,
            occurredAtUtcMs: occurredAtUtcMs,
            note: note,
            drawFromCashPool:
                direction == Direction.outflow && drawFromCashPool,
            source: source,
          );
      ref.read(quickLogDraftSessionProvider.notifier).clear();
      if (!mounted) return;
      Navigator.of(context).pop();
      if (widget.parentContext.mounted) {
        final kindWord = direction == Direction.outflow ? 'expense' : 'income';
        ScaffoldMessenger.maybeOf(widget.parentContext)?.showSnackBar(
          SnackBar(
            content: Text('Saved ${Money.formatGhs(amountPesewas)} $kindWord'),
          ),
        );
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);
    final categories =
        ref.watch(activeCategoriesStreamProvider).asData?.value ??
        const <Category>[];
    final rules =
        ref.watch(activeRulesStreamProvider).asData?.value ??
        const <CategoryRule>[];
    final cashPoolRemaining =
        ref.watch(cashPoolRemainingProvider).asData?.value ?? 0;

    final quickText = _quickTextController.text;
    final draft = QuickLogParser.parse(
      quickText,
      hasCashPool: cashPoolRemaining > 0,
      counterpartyRules: _ruleSlugMap(categories, rules),
    );
    final isHighConfidence =
        draft.confidence >= 0.75 &&
        draft.amountPesewas != null &&
        draft.amountPesewas! > 0;
    final quickCategoryId = _resolveCategoryId(draft, categories);
    final quickCategory = categories
        .where((c) => c.id == quickCategoryId)
        .firstOrNull;
    final quickDrawFromCash =
        draft.direction == Direction.outflow &&
        cashPoolRemaining > 0 &&
        (_overrideDrawFromCashPool ?? draft.drawFromCashPool);
    final quickExceedsPool =
        quickDrawFromCash &&
        draft.amountPesewas != null &&
        draft.amountPesewas! > cashPoolRemaining;

    final selectableCategories = categories
        .where((c) => c.id != DefaultCategoryIds.notSortedYet)
        .toList();
    final quickManualCategories = _quickManualCategories(selectableCategories);
    final nowUtc = ref.read(clockProvider)();

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 0,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Wraps onto two lines at large text sizes instead of overflowing.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Cancel'),
                ),
                Text(
                  _manualMode ? 'Manual entry' : 'Quick-log',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextButton(
                  key: const ValueKey('quick_log_mode_toggle'),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    if (_manualMode) {
                      setState(() {
                        _manualMode = false;
                        _errorText = null;
                      });
                    } else {
                      _switchToManual(draft: draft, categories: categories);
                    }
                  },
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: Text(_manualMode ? 'Quick text' : 'Manual form'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!_manualMode) ...[
              TextField(
                key: const ValueKey('quick_log_text_field'),
                controller: _quickTextController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Type what you spent or received',
                  hintText: 'e.g. 35 waakye cash',
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) {
                  ref
                      .read(quickLogDraftSessionProvider.notifier)
                      .setDraft(value);
                  setState(() {
                    _overrideCategoryId = null;
                    _overrideDrawFromCashPool = null;
                    _errorText = null;
                  });
                },
              ),
              const SizedBox(height: 16),
              if (isHighConfidence) ...[
                Column(
                  key: const ValueKey('quick_log_parse_strip'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                Text(
                                  draft.direction == Direction.outflow
                                      ? 'Expense'
                                      : 'Income',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: draft.direction == Direction.outflow
                                        ? semantic.negative
                                        : semantic.positive,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                WallyMoneyText(
                                  draft.amountPesewas!,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (quickCategory != null) ...[
                            const SizedBox(height: 8),
                            MergeSemantics(
                              child: Semantics(
                                hint: 'Tap to change category',
                                child: InkWell(
                                  key: const ValueKey(
                                    'quick_log_category_pill',
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () async {
                                    final chosen = await _pickCategory(
                                      categories,
                                      quickCategory.id,
                                    );
                                    if (chosen != null && mounted) {
                                      setState(
                                        () => _overrideCategoryId = chosen.id,
                                      );
                                    }
                                  },
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: 48,
                                    ),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 16,
                                          backgroundColor:
                                              CategoryColors.resolveFill(
                                                quickCategory.colorHex,
                                                theme.brightness,
                                              ).withValues(alpha: 0.14),
                                          child: Icon(
                                            categoryIconData(
                                              quickCategory.icon,
                                            ),
                                            size: 16,
                                            color:
                                                CategoryColors.resolveIconColor(
                                                  quickCategory.colorHex,
                                                  colors.surface,
                                                  theme.brightness,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            quickCategory.name,
                                            style: theme.textTheme.bodyLarge
                                                ?.copyWith(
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
                            ),
                          ],
                          if (draft.note.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Note: ${draft.note}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: semantic.mutedText,
                              ),
                            ),
                          ],
                          if (draft.direction == Direction.outflow &&
                              cashPoolRemaining > 0) ...[
                            const SizedBox(height: 6),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Paid from cash I withdrew'),
                              subtitle: Text(
                                'Cash pool available: ${Money.formatGhs(cashPoolRemaining)}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: semantic.mutedText,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              value: quickDrawFromCash,
                              onChanged: (val) {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _overrideDrawFromCashPool = val;
                                  _errorText = null;
                                });
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                  ],
                ),
                if (quickExceedsPool) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Amount exceeds Cash pool (${Money.formatGhs(cashPoolRemaining)})',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: semantic.negative,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ] else if (_errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorText!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: semantic.negative,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                WallyTactilePress(
                  child: FilledButton(
                    key: const ValueKey('quick_log_confirm_button'),
                    onPressed: _busy || quickExceedsPool
                        ? null
                        : () => _saveTransaction(
                            amountPesewas: draft.amountPesewas!,
                            direction: draft.direction,
                            categoryId: quickCategoryId,
                            occurredAtUtcMs: ref
                                .read(clockProvider)()
                                .millisecondsSinceEpoch,
                            note: draft.note.isEmpty
                                ? quickText.trim()
                                : draft.note,
                            drawFromCashPool: quickDrawFromCash,
                            source: TxnSource.quickLog,
                            cashPoolRemaining: cashPoolRemaining,
                          ),
                    style: FilledButton.styleFrom(
                      backgroundColor: WallyTheme.brandOf(context).primaryFill,
                      foregroundColor: WallyTheme.brandOf(context)
                          .onPrimaryFill,
                      shape: const StadiumBorder(),
                      minimumSize: const Size.fromHeight(50),
                    ),
                    child: Text(
                      'Save ${Money.formatGhs(draft.amountPesewas!)} '
                      '${draft.direction == Direction.outflow ? 'expense' : 'income'}',
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ] else ...[
                if (quickText.trim().isNotEmpty) ...[
                  Text(
                    'Wally needs an exact amount to save this automatically.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: semantic.mutedText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    key: const ValueKey('quick_log_continue_manual_button'),
                    onPressed: () =>
                        _switchToManual(draft: draft, categories: categories),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Continue in manual form'),
                  ),
                ] else ...[
                  Text(
                    'Try: "35 waakye cash", "20 trotro", or "500 salary".',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: semantic.mutedText,
                    ),
                  ),
                ],
              ],
            ] else
              QuickLogManualForm(
                amountController: _manualAmountController,
                noteController: _manualNoteController,
                direction: _manualDirection,
                selectedCategoryId: _manualCategoryId,
                quickCategories: quickManualCategories,
                hasCategories: selectableCategories.isNotEmpty,
                occurredAtUtcMs: _manualOccurredAtUtcMs,
                nowUtc: nowUtc,
                cashPoolRemaining: cashPoolRemaining,
                drawFromCashPool: _manualDrawFromCashPool,
                busy: _busy,
                errorText: _errorText,
                onDirectionChanged: (dir) {
                  setState(() {
                    _manualDirection = dir;
                    if (_manualDirection == Direction.inflow) {
                      _manualDrawFromCashPool = false;
                      _manualCategoryId = DefaultCategoryIds.income;
                    } else if (_manualCategoryId == DefaultCategoryIds.income) {
                      _manualCategoryId = DefaultCategoryIds.foodMarket;
                    }
                    _errorText = null;
                  });
                },
                onAmountChanged: () => setState(() => _errorText = null),
                onCategorySelected: (id) =>
                    setState(() => _manualCategoryId = id),
                onOpenAllCategories: () async {
                  final chosen = await _pickCategory(
                    categories,
                    _manualCategoryId,
                  );
                  if (chosen != null && mounted) {
                    setState(() => _manualCategoryId = chosen.id);
                  }
                },
                onPickDate: _pickManualDate,
                onDrawFromCashPoolChanged: (val) {
                  setState(() {
                    _manualDrawFromCashPool = val;
                    _errorText = null;
                  });
                },
                onSave: (amountPesewas) => _saveTransaction(
                  amountPesewas: amountPesewas,
                  direction: _manualDirection,
                  categoryId: _manualCategoryId,
                  occurredAtUtcMs: _manualOccurredAtUtcMs,
                  note: _manualNoteController.text,
                  drawFromCashPool: _manualDrawFromCashPool,
                  source: TxnSource.manual,
                  cashPoolRemaining: cashPoolRemaining,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
