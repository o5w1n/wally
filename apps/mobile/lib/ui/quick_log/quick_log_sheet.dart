import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/transaction_mutation_service.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/category_picker_sheet.dart';
import '../shared/wally_motion_widgets.dart';
import '../shared/wally_sheet.dart';
import '../theme/wally_theme.dart';
import 'quick_log_manual_form.dart';
import 'quick_log_parts.dart';

/// Opens the text-first Quick-log & Manual entry bottom sheet (FR-13, FR-14, ERR-1..5).
Future<void> showQuickLogSheet(BuildContext context) {
  return showWallySheet<void>(
    context: context,
    builder: (sheetContext) => _QuickLogSheetBody(parentContext: context),
  );
}

/// Opens the manual form filled in from a message Wally couldn't read. Saving
/// takes the message out of Unrecognised.
Future<void> showRecordMessageSheet(
  BuildContext context, {
  required RawMessage raw,
}) {
  return showWallySheet<void>(
    context: context,
    builder: (sheetContext) =>
        _QuickLogSheetBody(parentContext: context, recording: raw),
  );
}

class _QuickLogSheetBody extends ConsumerStatefulWidget {
  const _QuickLogSheetBody({required this.parentContext, this.recording});

  final BuildContext parentContext;

  /// The unread MoMo message this entry stands for, if any.
  final RawMessage? recording;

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
  Direction? _overrideDirection;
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
    final recording = widget.recording;
    if (recording != null) _startFrom(recording);
  }

  /// The category read from the message being recorded.
  String? _hintedCategoryId;

  void _startFrom(RawMessage raw) {
    final hints = AlertHints.of(raw.body);
    final amount = hints.amountPesewas;
    _manualMode = true;
    _manualOccurredAtUtcMs = raw.receivedAt;
    _manualDirection = hints.direction;
    if (amount != null) {
      _manualAmountController.text = Money.formatPlain(amount);
    }
    _manualCategoryId = hints.direction == Direction.inflow
        ? DefaultCategoryIds.income
        : hints.isAirtimeOrData
        ? DefaultCategoryIds.airtimeData
        : DefaultCategoryIds.notSortedYet;
    _hintedCategoryId = _manualCategoryId;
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

  /// The parsed category, unless the user picked one or flipped the
  /// direction away from what the parser read.
  String _quickCategoryId(QuickLogDraft draft, List<Category> categories) {
    final direction = _overrideDirection ?? draft.direction;
    if (_overrideCategoryId == null && direction != draft.direction) {
      return direction == Direction.inflow
          ? DefaultCategoryIds.income
          : DefaultCategoryIds.foodMarket;
    }
    return _resolveCategoryId(draft, categories);
  }

  void _switchToManual({
    required QuickLogDraft draft,
    required Direction direction,
    required List<Category> categories,
  }) {
    final typed = _quickTextController.text.trim();
    if (_manualNoteController.text.trim().isEmpty && typed.isNotEmpty) {
      _manualNoteController.text = typed;
    }
    if (_manualAmountController.text.trim().isEmpty &&
        draft.amountPesewas != null &&
        draft.amountPesewas! > 0) {
      _manualAmountController.text = Money.formatPlain(draft.amountPesewas!);
    }
    _manualDirection = direction;
    _manualCategoryId = _quickCategoryId(draft, categories);
    _manualDrawFromCashPool =
        direction == Direction.outflow &&
        (_overrideDrawFromCashPool ?? draft.drawFromCashPool);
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
    return showCategoryPickerSheet(
      context,
      title: 'Choose category',
      categories: selectable,
      currentCategoryId: currentCategoryId,
      keyPrefix: 'quick_log_pick_category',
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
    // Leads the strip, so a choice Wally made is never off screen.
    final fromMessage = ordered.indexWhere((c) => c.id == _hintedCategoryId);
    if (fromMessage > 0) ordered.insert(0, ordered.removeAt(fromMessage));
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
        _errorText = quickLogOverCashText(cashPoolRemaining);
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
          _errorText = quickLogOverCashText(e.availablePesewas);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recordMessage(RawMessage raw, int amountPesewas) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      HapticFeedback.lightImpact();
      final sortService = ref.read(sortServiceProvider);
      final messenger = ScaffoldMessenger.maybeOf(widget.parentContext);
      final token = await ref
          .read(transactionMutationServiceProvider)
          .recordMessage(
            rawId: raw.id,
            amountPesewas: amountPesewas,
            direction: _manualDirection,
            categoryId: _manualCategoryId,
            occurredAtUtcMs: _manualOccurredAtUtcMs,
            note: _manualNoteController.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      final kindWord = _manualDirection == Direction.outflow
          ? 'expense'
          : 'income';
      showWallyUndoSnackBarWithMessenger(
        messenger,
        message: 'Recorded ${Money.formatGhs(amountPesewas)} $kindWord',
        onUndo: () => sortService.undo(token),
      );
    } on MessageAlreadyReadException {
      if (mounted) {
        setState(() {
          _errorText = 'This message is already handled. Check Activity';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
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
    final quickDirection = _overrideDirection ?? draft.direction;
    final quickCategoryId = _quickCategoryId(draft, categories);
    final quickCategory = categories
        .where((c) => c.id == quickCategoryId)
        .firstOrNull;
    final quickDrawFromCash =
        quickDirection == Direction.outflow &&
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
    final recording = widget.recording;

    final cancel = Align(
      alignment: Alignment.centerLeft,
      child: WallySheetDismissButton(
        label: 'Cancel',
        onPressed: () => Navigator.of(context).pop(),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: 16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: _manualMode
          ? QuickLogManualForm(
              amountController: _manualAmountController,
              noteController: _manualNoteController,
              direction: _manualDirection,
              selectedCategoryId: _manualCategoryId,
              quickCategories: quickManualCategories,
              hasCategories: selectableCategories.isNotEmpty,
              occurredAtUtcMs: _manualOccurredAtUtcMs,
              nowUtc: nowUtc,
              // A MoMo payment never comes out of withdrawn cash.
              cashPoolRemaining: recording == null ? cashPoolRemaining : 0,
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
                    _manualCategoryId = recording == null
                        ? DefaultCategoryIds.foodMarket
                        : DefaultCategoryIds.notSortedYet;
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
              onSave: (amountPesewas) => recording != null
                  ? _recordMessage(recording, amountPesewas)
                  : _saveTransaction(
                      amountPesewas: amountPesewas,
                      direction: _manualDirection,
                      categoryId: _manualCategoryId,
                      occurredAtUtcMs: _manualOccurredAtUtcMs,
                      note: _manualNoteController.text,
                      drawFromCashPool: _manualDrawFromCashPool,
                      source: TxnSource.manual,
                      cashPoolRemaining: cashPoolRemaining,
                    ),
              header: recording == null
                  ? cancel
                  : _RecordingHeader(raw: recording),
              modeToggle: recording != null
                  ? null
                  : QuickLogModeRow(
                      key: const ValueKey('quick_log_mode_toggle'),
                      label: 'Type it instead',
                      icon: Icons.keyboard_outlined,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _manualMode = false;
                          _errorText = null;
                        });
                      },
                    ),
            )
          : QuickLogPinnedLayout(
              footer: [
                if (isHighConfidence) ...[
                  if (quickExceedsPool)
                    QuickLogError(quickLogOverCashText(cashPoolRemaining))
                  else if (_errorText != null)
                    QuickLogError(_errorText!),
                  const SizedBox(height: 12),
                  WallyTactilePress(
                    child: FilledButton(
                      key: const ValueKey('quick_log_confirm_button'),
                      onPressed: _busy || quickExceedsPool
                          ? null
                          : () => _saveTransaction(
                              amountPesewas: draft.amountPesewas!,
                              direction: quickDirection,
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
                        backgroundColor: brand.primaryFill,
                        foregroundColor: brand.onPrimaryFill,
                        shape: const StadiumBorder(),
                        minimumSize: const Size.fromHeight(52),
                      ),
                      child: Text(
                        'Save ${Money.formatGhs(draft.amountPesewas!)} '
                        '${quickDirection == Direction.outflow ? 'expense' : 'income'}',
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
              children: [
                cancel,
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('quick_log_text_field'),
                  controller: _quickTextController,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  style: theme.textTheme.bodyLarge,
                  decoration: InputDecoration(
                    labelText: 'Spent or received',
                    hintText: '35 waakye cash',
                    filled: true,
                    fillColor: brand.inset,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                  ),
                  onChanged: (value) {
                    ref
                        .read(quickLogDraftSessionProvider.notifier)
                        .setDraft(value);
                    setState(() {
                      _overrideCategoryId = null;
                      _overrideDrawFromCashPool = null;
                      _overrideDirection = null;
                      _errorText = null;
                    });
                  },
                ),
                if (isHighConfidence) ...[
                  Column(
                    key: const ValueKey('quick_log_parse_strip'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 24),
                      Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: WallyMoneyText(
                            draft.amountPesewas!,
                            style: theme.textTheme.displaySmall,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      QuickLogDirectionToggle(
                        direction: quickDirection,
                        onChanged: (dir) => setState(() {
                          _overrideDirection = dir;
                          _overrideCategoryId = null;
                          _errorText = null;
                        }),
                      ),
                      const SizedBox(height: 24),
                      QuickLogRowGroup(
                        children: [
                          if (quickCategory != null)
                            QuickLogCategoryRow(
                              key: const ValueKey('quick_log_category_pill'),
                              category: quickCategory,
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
                            ),
                          if (draft.note.isNotEmpty)
                            QuickLogRow(
                              leading: Icon(
                                Icons.notes,
                                size: 22,
                                color: semantic.mutedText,
                              ),
                              label: draft.note,
                              muted: true,
                            ),
                          if (quickDirection == Direction.outflow &&
                              cashPoolRemaining > 0)
                            QuickLogCashRow(
                              value: quickDrawFromCash,
                              cashPoolRemaining: cashPoolRemaining,
                              onChanged: (val) => setState(() {
                                _overrideDrawFromCashPool = val;
                                _errorText = null;
                              }),
                            ),
                        ],
                      ),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  Text(
                    quickText.trim().isEmpty
                        ? 'Like "20 trotro" or "500 salary"'
                        : 'Add an amount, or use the full form',
                    key: const ValueKey('quick_log_helper'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: semantic.mutedText,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                QuickLogModeRow(
                  key: const ValueKey('quick_log_mode_toggle'),
                  label: 'Use the full form',
                  icon: Icons.edit_note,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _switchToManual(
                      draft: draft,
                      direction: quickDirection,
                      categories: categories,
                    );
                  },
                ),
              ],
            ),
    );
  }
}

/// The message being recorded, so the amount can be checked against it.
class _RecordingHeader extends ConsumerStatefulWidget {
  const _RecordingHeader({required this.raw});

  final RawMessage raw;

  @override
  ConsumerState<_RecordingHeader> createState() => _RecordingHeaderState();
}

class _RecordingHeaderState extends ConsumerState<_RecordingHeader> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blur =
        ref.watch(appStateStreamProvider).asData?.value.balanceBlur ?? false;
    final hidden = blur && !_revealed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WallySheetHeader(
          leading: WallySheetDismissButton(
            label: 'Cancel',
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: 'Record it myself',
        ),
        const SizedBox(height: 4),
        Container(
          key: const ValueKey('recording_message'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: WallyTheme.brandOf(context).inset,
            borderRadius: BorderRadius.circular(16),
          ),
          child: hidden
              ? Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Message hidden',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('recording_reveal_button'),
                      onPressed: () => setState(() => _revealed = true),
                      style: TextButton.styleFrom(
                        foregroundColor: WallyTheme.brandOf(context)
                            .primaryFill,
                        minimumSize: const Size(48, 48),
                      ),
                      child: const Text('Show'),
                    ),
                  ],
                )
              : Text(widget.raw.body.trim(), style: theme.textTheme.bodyMedium),
        ),
        const SizedBox(height: 8),
        Text(
          'Check the amount against the message before you save',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: WallyTheme.semanticOf(context).mutedText,
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
