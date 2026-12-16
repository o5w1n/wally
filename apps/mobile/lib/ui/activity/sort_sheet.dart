import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/categoriser.dart';
import '../../domain/sort_service.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/wally_motion_widgets.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';

/// Opens the To Sort bottom sheet for [txn] (FR-11, VIS-4, CLO-2, REV-1).
Future<void> showSortSheet(
  BuildContext context, {
  required Transaction txn,
}) async {
  final parentMessenger = ScaffoldMessenger.maybeOf(context);
  final sortService = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(sortServiceProvider);
  SortUndoToken? pendingSingleSortToken;
  String? pendingCategoryName;
  var snackBarShown = false;

  await showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
    builder: (sheetContext) => _SortSheetBody(
      txn: txn,
      onSingleSorted: (token, categoryName) {
        pendingSingleSortToken = token;
        pendingCategoryName = categoryName;
      },
      onComplete: ({required SortUndoToken token, required String message}) {
        snackBarShown = true;
        Navigator.of(sheetContext).pop();
        showWallyUndoSnackBarWithMessenger(
          parentMessenger,
          message: message,
          onUndo: () => sortService.undo(token),
        );
      },
    ),
  );

  // If the user closed the sheet after the initial tap without clicking
  // "Always use" or "Just this once", still surface the 5-second Undo SnackBar.
  if (!snackBarShown && pendingSingleSortToken != null) {
    final token = pendingSingleSortToken!;
    final catName = pendingCategoryName ?? 'category';
    showWallyUndoSnackBarWithMessenger(
      parentMessenger,
      message: 'Sorted as $catName',
      onUndo: () => sortService.undo(token),
    );
  }
}

class _SortSheetBody extends ConsumerStatefulWidget {
  const _SortSheetBody({
    required this.txn,
    required this.onSingleSorted,
    required this.onComplete,
  });

  final Transaction txn;
  final void Function(SortUndoToken token, String categoryName) onSingleSorted;
  final void Function({required SortUndoToken token, required String message})
  onComplete;

  @override
  ConsumerState<_SortSheetBody> createState() => _SortSheetBodyState();
}

class _SortSheetBodyState extends ConsumerState<_SortSheetBody> {
  List<String> _suggestedIds = const [];
  SortUndoToken? _initialToken;
  Category? _chosenCategory;
  int _matchingPastCount = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
  }

  Future<void> _loadSuggestions() async {
    final service = ref.read(sortServiceProvider);
    final ids = await service.suggestedCategoryIds(widget.txn);
    if (!mounted) return;
    setState(() {
      _suggestedIds = ids;
    });
  }

  bool get _hasCounterparty =>
      Categoriser.normalizeId(widget.txn.counterpartyId) != null ||
      Categoriser.normalizeName(widget.txn.counterpartyName) != null;

  String get _counterpartyLabel {
    final name = widget.txn.counterpartyName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final id = widget.txn.counterpartyId?.trim();
    if (id != null && id.isNotEmpty) return id;
    return 'this counterparty';
  }

  Future<void> _onTapCategory(Category cat) async {
    if (_busy) return;
    setState(() {
      _busy = true;
    });
    try {
      HapticFeedback.lightImpact();
      final service = ref.read(sortServiceProvider);
      final token = await service.sort(widget.txn.id, cat.id);
      if (!mounted) return;

      if (!_hasCounterparty) {
        widget.onComplete(token: token, message: 'Sorted as ${cat.name}');
        return;
      }

      widget.onSingleSorted(token, cat.name);
      final pastCount = await service.countUneditedForCounterparty(widget.txn);
      if (!mounted) return;
      setState(() {
        _initialToken = token;
        _chosenCategory = cat;
        _matchingPastCount = pastCount;
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _onAlwaysUseRule() async {
    final token = _initialToken;
    final cat = _chosenCategory;
    if (_busy || token == null || cat == null) return;

    setState(() {
      _busy = true;
    });
    try {
      HapticFeedback.lightImpact();
      final combinedToken = await ref
          .read(sortServiceProvider)
          .saveRuleAfterSort(
            baseToken: token,
            txnId: widget.txn.id,
            categoryId: cat.id,
          );
      if (!mounted) return;
      final totalChanged = combinedToken.snapshots.length;
      final batchCount = totalChanged - 1;
      final message = batchCount > 0
          ? '$batchCount past sends moved to ${cat.name}'
          : 'Always using ${cat.name} for $_counterpartyLabel';
      widget.onComplete(token: combinedToken, message: message);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  void _onJustOnce() {
    final token = _initialToken;
    final cat = _chosenCategory;
    if (token == null || cat == null) return;
    widget.onComplete(token: token, message: 'Sorted as ${cat.name}');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final nowUtc = ref.watch(clockProvider)();
    final categoriesAsync = ref.watch(activeCategoriesStreamProvider);
    final allCategories = categoriesAsync.asData?.value ?? const <Category>[];

    final selectable = allCategories
        .where(
          (c) =>
              c.id != DefaultCategoryIds.notSortedYet &&
              (c.kind == CategoryKind.spend ||
                  c.kind == CategoryKind.transfer ||
                  c.kind == CategoryKind.cash),
        )
        .toList();
    final byId = {for (final c in selectable) c.id: c};
    final suggested = _suggestedIds
        .map((id) => byId[id])
        .whereType<Category>()
        .toList();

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
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Cancel'),
                ),
                Expanded(
                  child: Text(
                    'To Sort',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                // Balances the Cancel button so the title stays centred.
                const SizedBox(width: 64),
              ],
            ),
            const SizedBox(height: 8),
            // VIS-4: repeat counterparty, amount, and timestamp inline.
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                border: Border.all(color: brand.subtleTrack),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Builder(
                builder: (context) {
                  final stacked =
                      MediaQuery.textScalerOf(context).scale(1) >= 1.5;
                  final details = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.txn.counterpartyName?.trim().isNotEmpty == true
                            ? widget.txn.counterpartyName!
                            : (widget.txn.reference?.trim().isNotEmpty == true
                                  ? widget.txn.reference!
                                  : 'MoMo send'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AccraTime.formatRelativeDateTime(
                          widget.txn.occurredAt,
                          nowUtc: nowUtc,
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                        ),
                      ),
                    ],
                  );
                  final amount = WallyMoneyText(
                    widget.txn.direction == Direction.inflow
                        ? widget.txn.amountPesewas
                        : -widget.txn.amountPesewas,
                    showSign: true,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  );
                  if (stacked) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [details, const SizedBox(height: 8), amount],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: details),
                      const SizedBox(width: 12),
                      amount,
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
            if (_chosenCategory != null) ...[
              Text(
                'Always use ${_chosenCategory!.name} for $_counterpartyLabel?',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _matchingPastCount > 0
                    ? 'Updates $_matchingPastCount past ${_matchingPastCount == 1 ? 'send' : 'sends'} and future sends automatically.'
                    : 'Future sends to $_counterpartyLabel will be sorted automatically.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: semantic.mutedText,
                ),
              ),
              const SizedBox(height: 20),
              WallyTactilePress(
                child: FilledButton(
                  key: const ValueKey('sort_always_use_button'),
                  onPressed: _busy ? null : _onAlwaysUseRule,
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text('Always use ${_chosenCategory!.name}'),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                key: const ValueKey('sort_just_once_button'),
                onPressed: _busy ? null : _onJustOnce,
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Just this once'),
              ),
            ] else ...[
              if (suggested.isNotEmpty) ...[
                Text(
                  'Suggested',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: semantic.mutedText,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final cat in suggested)
                      ActionChip(
                        avatar: Icon(
                          categoryIconData(cat.icon),
                          size: 18,
                          color: CategoryColors.resolveIconColor(
                            cat.colorHex,
                            theme.cardTheme.color ?? theme.colorScheme.surface,
                            theme.brightness,
                          ),
                        ),
                        label: Text(cat.name),
                        onPressed: _busy ? null : () => _onTapCategory(cat),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              Text(
                'All categories',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: semantic.mutedText,
                ),
              ),
              const SizedBox(height: 8),
              for (final cat in selectable)
                ListTile(
                  key: ValueKey('sort_category_${cat.slug}'),
                  minVerticalPadding: 10,
                  leading: CircleAvatar(
                    radius: 20,
                    backgroundColor: CategoryColors.resolveFill(
                      cat.colorHex,
                      theme.brightness,
                    ).withValues(alpha: 0.14),
                    child: Icon(
                      categoryIconData(cat.icon),
                      color: CategoryColors.resolveIconColor(
                        cat.colorHex,
                        theme.cardTheme.color ?? theme.colorScheme.surface,
                        theme.brightness,
                      ),
                    ),
                  ),
                  title: Text(cat.name),
                  onTap: _busy ? null : () => _onTapCategory(cat),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
