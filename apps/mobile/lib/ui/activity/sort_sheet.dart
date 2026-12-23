import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/categoriser.dart';
import '../../domain/sort_service.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_motion_widgets.dart';
import '../shared/wally_sheet.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';

/// Opens the To Sort bottom sheet for [txn] (FR-11, FR-12c, VIS-4, CLO-2, REV-1).
///
/// With [queueLength], the sheet belongs to the To sort queue: after each send
/// it moves on to the next one instead of closing.
Future<void> showSortSheet(
  BuildContext context, {
  required Transaction txn,
  bool openedFromNotification = false,
  int? queueLength,
}) async {
  final parentMessenger = ScaffoldMessenger.maybeOf(context);
  final sortService = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(sortServiceProvider);
  // The latest sort, so closing the sheet at any point still offers Undo.
  _LastSort? lastSort;

  await showWallySheet<void>(
    context: context,
    builder: (sheetContext) => queueLength == null
        ? _SortSheetBody(
            txn: txn,
            openedFromNotification: openedFromNotification,
            onSingleSorted: (sort) => lastSort = sort,
            onComplete: (sort) {
              lastSort = sort;
              Navigator.of(sheetContext).pop();
            },
            onGone: () => Navigator.of(sheetContext).pop(),
          )
        : _SortRun(
            first: txn,
            queueLength: queueLength,
            onLastSortChanged: (sort) => lastSort = sort,
          ),
  );

  final sort = lastSort;
  if (sort != null) {
    showWallyUndoSnackBarWithMessenger(
      parentMessenger,
      message: sort.message,
      onUndo: () => sortService.undo(sort.token),
    );
  }
}

typedef _LastSort = ({SortUndoToken token, String message});

/// Sorts the To sort queue in one sitting: the same person's sends first, then
/// the newest. The snackbar sits behind the sheet, so Undo lives in here until
/// the sheet closes.
class _SortRun extends ConsumerStatefulWidget {
  const _SortRun({
    required this.first,
    required this.queueLength,
    required this.onLastSortChanged,
  });

  final Transaction first;
  final int queueLength;
  final ValueChanged<_LastSort?> onLastSortChanged;

  @override
  ConsumerState<_SortRun> createState() => _SortRunState();
}

class _SortRunState extends ConsumerState<_SortRun> {
  late Transaction _txn = widget.first;
  late int _left = widget.queueLength;
  final Set<String> _skipped = {};
  _LastSort? _last;
  Transaction? _lastTxn;
  bool _stale = false;
  bool _sortedAny = false;
  bool _moving = false;

  /// Each stop gets fresh state, including a send Undo comes back to.
  int _stop = 0;

  Future<List<Transaction>> _queue() async {
    final all = await ref
        .read(databaseProvider)
        .transactionDao
        .listInCategory(DefaultCategoryIds.notSortedYet);
    return all.where((t) => !_skipped.contains(t.id)).toList();
  }

  bool _samePerson(Transaction other) {
    final id = Categoriser.normalizeId(_txn.counterpartyId);
    if (id != null) return Categoriser.normalizeId(other.counterpartyId) == id;
    final name = Categoriser.normalizeName(_txn.counterpartyName);
    return name != null &&
        Categoriser.normalizeName(other.counterpartyName) == name;
  }

  Future<void> _moveOn() async {
    if (_moving) return;
    _moving = true;
    try {
      final queue = await _queue();
      if (!mounted) return;
      final next = queue.where(_samePerson).firstOrNull ?? queue.firstOrNull;
      if (next == null) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _txn = next;
        _left = queue.length;
        _stop++;
      });
    } finally {
      _moving = false;
    }
  }

  void _onSorted(_LastSort sort) {
    if (_moving) return;
    _last = sort;
    _lastTxn = _txn;
    _stale = false;
    _sortedAny = true;
    widget.onLastSortChanged(sort);
    _moveOn();
  }

  void _onSkip() {
    if (_moving) return;
    _skipped.add(_txn.id);
    _moveOn();
  }

  Future<void> _onUndo() async {
    final last = _last;
    final lastTxn = _lastTxn;
    if (_moving || last == null || lastTxn == null) return;
    _moving = true;
    try {
      final result = await ref.read(sortServiceProvider).undo(last.token);
      final queue = await _queue();
      if (!mounted) return;
      widget.onLastSortChanged(null);
      setState(() {
        _last = null;
        _stale = result == UndoResult.stale;
        if (!_stale) {
          _txn = queue.where((t) => t.id == lastTxn.id).firstOrNull ?? _txn;
          _left = queue.length;
          _stop++;
        }
      });
    } finally {
      _moving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _last;
    final body = _SortSheetBody(
      txn: _txn,
      openedFromNotification: false,
      run: (
        title: '$_left to sort',
        closeLabel: _sortedAny ? 'Done' : 'Cancel',
        onSkip: _onSkip,
        notice: last != null
            ? _SortRunNotice(message: last.message, onUndo: _onUndo)
            : _stale
            ? const _SortRunNotice(
                message: 'This transaction changed. Edit it in Activity',
              )
            : null,
      ),
      onSingleSorted: widget.onLastSortChanged,
      onComplete: _onSorted,
      onGone: _moveOn,
    );
    return TweenAnimationBuilder<double>(
      key: ValueKey(_stop),
      tween: Tween(begin: _stop == 0 ? 1 : 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : WallyMotion.standard,
      curve: WallyMotion.easeOut,
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
      child: body,
    );
  }
}

/// What just happened to the send before this one, with a way back.
class _SortRunNotice extends StatelessWidget {
  const _SortRunNotice({required this.message, this.onUndo});

  final String message;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.only(left: 16),
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        color: brand.inset,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(message, style: theme.textTheme.bodyMedium),
              ),
            ),
          ),
          if (onUndo != null)
            TextButton(
              key: const ValueKey('sort_run_undo'),
              onPressed: onUndo,
              style: TextButton.styleFrom(
                foregroundColor: brand.primaryFill,
                minimumSize: const Size(48, 48),
              ),
              child: const Text('Undo'),
            )
          else
            const SizedBox(width: 16),
        ],
      ),
    );
  }
}

/// How the sheet looks while it works through the queue.
typedef _SortRunChrome = ({
  String title,
  String closeLabel,
  VoidCallback onSkip,
  Widget? notice,
});

class _SortSheetBody extends ConsumerStatefulWidget {
  const _SortSheetBody({
    required this.txn,
    required this.openedFromNotification,
    required this.onSingleSorted,
    required this.onComplete,
    required this.onGone,
    this.run,
  });

  final Transaction txn;
  final bool openedFromNotification;

  /// The category is saved; "Always use" is still to be answered.
  final ValueChanged<_LastSort> onSingleSorted;
  final ValueChanged<_LastSort> onComplete;

  /// The send was sorted or deleted somewhere else while this was open.
  final VoidCallback onGone;
  final _SortRunChrome? run;

  @override
  ConsumerState<_SortSheetBody> createState() => _SortSheetBodyState();
}

class _SortSheetBodyState extends ConsumerState<_SortSheetBody> {
  List<String> _suggestedIds = const [];
  SortUndoToken? _initialToken;
  Category? _chosenCategory;
  int _matchingPastCount = 0;
  bool _busy = false;
  bool _sortingLocally = false;
  bool _autoClosed = false;
  StreamSubscription<Transaction?>? _txnWatchSub;

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
    if (widget.txn.categoryId == DefaultCategoryIds.notSortedYet) {
      _txnWatchSub = ref
          .read(databaseProvider)
          .transactionDao
          .watchById(widget.txn.id)
          .listen((latest) {
            if (!mounted ||
                _autoClosed ||
                _initialToken != null ||
                _sortingLocally) {
              return;
            }
            if (latest == null ||
                latest.deletedAt != null ||
                latest.categoryId != DefaultCategoryIds.notSortedYet) {
              _autoClosed = true;
              widget.onGone();
            }
          });
    }
  }

  @override
  void dispose() {
    _txnWatchSub?.cancel();
    super.dispose();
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
    if (name != null && name.isNotEmpty) return displayName(name);
    final id = widget.txn.counterpartyId?.trim();
    if (id != null && id.isNotEmpty) return id;
    return 'this counterparty';
  }

  Future<void> _onTapCategory(Category cat) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _sortingLocally = true;
    });
    try {
      HapticFeedback.lightImpact();
      final service = ref.read(sortServiceProvider);
      final token = await service.sort(widget.txn.id, cat.id);
      unawaited(
        ref
            .read(smsBridgeProvider)
            .cancelToSortNotification(widget.txn.id)
            .catchError((_) {}),
      );
      if (!mounted) return;

      if (!_hasCounterparty) {
        widget.onComplete((token: token, message: 'Sorted as ${cat.name}'));
        return;
      }

      widget.onSingleSorted((token: token, message: 'Sorted as ${cat.name}'));
      final pastCount = await service.countUneditedForCounterparty(widget.txn);
      if (!mounted) return;
      setState(() {
        _initialToken = token;
        _chosenCategory = cat;
        _matchingPastCount = pastCount;
      });
    } catch (_) {
      _sortingLocally = false;
      rethrow;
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
          ? '$batchCount past ${batchCount == 1 ? 'send' : 'sends'} moved to ${cat.name}'
          : 'Always using ${cat.name} for $_counterpartyLabel';
      widget.onComplete((token: combinedToken, message: message));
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
    widget.onComplete((token: token, message: 'Sorted as ${cat.name}'));
  }

  Future<void> _onTapNewCategory(List<Category> activeCategories) async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    final result = await showWallySheet<_NewCategoryResult>(
      context: context,
      builder: (_) =>
          _QuickNewCategorySheet(activeCategories: activeCategories),
    );
    if (!mounted || result == null) return;
    await _onTapCategory(result.category);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final nowUtc = ref.watch(clockProvider)();
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final showNotificationHint =
        widget.openedFromNotification &&
        !(appState?.notificationSortUsed ?? false) &&
        _chosenCategory == null;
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

    final ordered = [
      ...suggested,
      ...selectable.where((c) => !_suggestedIds.contains(c.id)),
    ];
    final txn = widget.txn;
    final rawName = txn.counterpartyName?.trim();
    final title = rawName != null && rawName.isNotEmpty
        ? displayName(rawName)
        : (txn.reference?.trim().isNotEmpty == true
              ? txn.reference!
              : 'MoMo send');
    final isInflow = txn.direction == Direction.inflow;
    final reference = txn.reference?.trim() ?? '';
    final run = widget.run;
    final choosing = _chosenCategory == null;

    return Padding(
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
            leading: WallySheetDismissButton(
              // Picking a category saves it, so there's nothing to cancel.
              label: run != null && !choosing
                  ? 'Done'
                  : run?.closeLabel ?? 'Cancel',
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: run?.title ?? 'To sort',
            trailing: run != null && choosing
                ? TextButton(
                    key: const ValueKey('sort_run_skip'),
                    onPressed: _busy ? null : run.onSkip,
                    style: TextButton.styleFrom(
                      foregroundColor: brand.primaryFill,
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      alignment: AlignmentDirectional.centerEnd,
                    ),
                    child: const Text('Skip'),
                  )
                : null,
          ),
          if (choosing) ?run?.notice,
          if (showNotificationHint)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Next time, tap a category right in the notification',
                key: const ValueKey('sort_notification_hint'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: semantic.mutedText,
                ),
              ),
            ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  // VIS-4: repeat counterparty, amount, and timestamp inline.
                  MergeSemantics(
                    child: Column(
                      key: const ValueKey('sort_summary'),
                      children: [
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        // What the user typed in MoMo is often the answer.
                        if (reference.isNotEmpty && reference != title.trim())
                          Text(
                            '“$reference”',
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge,
                          ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: WallyMoneyText(
                            txn.amountPesewas,
                            showSign: isInflow,
                            style: theme.textTheme.headlineLarge?.copyWith(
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
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: semantic.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_chosenCategory != null) ...[
                    Text(
                      'Always use ${_chosenCategory!.name} for $_counterpartyLabel?',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _matchingPastCount > 0
                          ? 'Updates $_matchingPastCount past ${_matchingPastCount == 1 ? 'send' : 'sends'} and future ones'
                          : 'Future sends will sort themselves',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: semantic.mutedText,
                      ),
                    ),
                    const SizedBox(height: 24),
                    WallyTactilePress(
                      child: FilledButton(
                        key: const ValueKey('sort_always_use_button'),
                        onPressed: _busy ? null : _onAlwaysUseRule,
                        style: FilledButton.styleFrom(
                          backgroundColor: brand.primaryFill,
                          foregroundColor: brand.onPrimaryFill,
                          shape: const StadiumBorder(),
                          minimumSize: const Size.fromHeight(52),
                        ),
                        child: Text('Always use ${_chosenCategory!.name}'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      key: const ValueKey('sort_just_once_button'),
                      onPressed: _busy ? null : _onJustOnce,
                      style: TextButton.styleFrom(
                        shape: const StadiumBorder(),
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Just this once'),
                    ),
                  ] else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        const gap = 4.0;
                        final columns = _sortColumns(
                          context,
                          ordered,
                          constraints.maxWidth,
                          gap,
                        );
                        final tileWidth =
                            (constraints.maxWidth - gap * (columns - 1)) /
                            columns;
                        // Best guesses fill at most one row of the grid, so
                        // a tinted guess never shares a row with a plain
                        // tile. Any guess past that goes back in its place.
                        final guesses = columns == 1
                            ? suggested
                            : suggested.take(columns).toList();
                        final rest = selectable
                            .where((c) => !guesses.contains(c))
                            .toList();
                        Widget grid(
                          List<Category> cats,
                          bool isGuess, {
                          bool includeAddTile = false,
                        }) => Wrap(
                          spacing: gap,
                          runSpacing: 8,
                          children: [
                            for (final cat in cats)
                              SizedBox(
                                width: tileWidth,
                                child: _SortTile(
                                  key: ValueKey('sort_category_${cat.slug}'),
                                  category: cat,
                                  suggested: isGuess,
                                  horizontal: columns == 1,
                                  onTap: _busy
                                      ? null
                                      : () => _onTapCategory(cat),
                                ),
                              ),
                            if (includeAddTile)
                              SizedBox(
                                width: tileWidth,
                                child: _NewCategoryTile(
                                  horizontal: columns == 1,
                                  onTap: _busy
                                      ? null
                                      : () => _onTapNewCategory(allCategories),
                                ),
                              ),
                          ],
                        );
                        // The tints share one height, so a one-line name
                        // beside a two-line name still reads as a row.
                        Widget guessRow() => IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (i, cat) in guesses.indexed) ...[
                                if (i > 0) const SizedBox(width: gap),
                                SizedBox(
                                  width: tileWidth,
                                  child: _SortTile(
                                    key: ValueKey('sort_category_${cat.slug}'),
                                    category: cat,
                                    suggested: true,
                                    onTap: _busy
                                        ? null
                                        : () => _onTapCategory(cat),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (guesses.isNotEmpty) ...[
                              columns == 1 ? grid(guesses, true) : guessRow(),
                              const SizedBox(height: 8),
                            ],
                            grid(rest, false, includeAddTile: true),
                          ],
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The most columns (up to three) in which every category's longest word
/// fits on its own line at the current text size. One column means a list.
int _sortColumns(
  BuildContext context,
  List<Category> categories,
  double width,
  double gap,
) {
  final style = _SortTile.labelStyle(Theme.of(context));
  final scaler = MediaQuery.textScalerOf(context);
  var widest = 0.0;
  final labels = [...categories.map((c) => c.name), 'New category'];
  for (final label in labels) {
    for (final word in label.split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
  }
  for (var columns = 3; columns > 1; columns--) {
    final inner =
        (width - gap * (columns - 1)) / columns - _SortTile.stackPadding * 2;
    if (inner >= widest) return columns;
  }
  return 1;
}

/// A solid category disc over its name. Wally's best guesses come first and
/// sit on a tint, so they read as suggestions without a second list.
class _SortTile extends StatelessWidget {
  const _SortTile({
    super.key,
    required this.category,
    required this.suggested,
    required this.onTap,
    this.horizontal = false,
  });

  final Category category;
  final bool suggested;
  final bool horizontal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    return Semantics(
      button: true,
      hint: suggested ? 'Suggested' : null,
      child: Material(
        color: suggested ? brand.inset : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: horizontal ? _row(theme) : _stack(theme),
        ),
      ),
    );
  }

  Widget _stack(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(stackPadding, 12, stackPadding, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CategoryDisc(category: category, size: 52),
          const SizedBox(height: 8),
          Text(
            category.name,
            textAlign: TextAlign.center,
            style: labelStyle(theme),
          ),
        ],
      ),
    );
  }

  Widget _row(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          CategoryDisc(category: category, size: 44),
          const SizedBox(width: 16),
          Expanded(child: Text(category.name, style: labelStyle(theme))),
        ],
      ),
    );
  }

  static const double stackPadding = 0;

  static TextStyle? labelStyle(ThemeData theme) => theme.textTheme.bodyMedium
      ?.copyWith(fontWeight: FontWeight.w500, height: 1.25);
}

class _NewCategoryTile extends StatelessWidget {
  const _NewCategoryTile({required this.horizontal, required this.onTap});

  final bool horizontal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    Widget disc(double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: brand.ink.withValues(alpha: 0.06),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.add, size: size * 0.46, color: brand.primaryFill),
    );
    final labelStyle = _SortTile.labelStyle(theme)
        ?.copyWith(color: brand.primaryFill);

    return Semantics(
      button: true,
      label: 'New category',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        key: const ValueKey('sort_new_category_tile'),
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: horizontal
              ? Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      disc(44),
                      const SizedBox(width: 16),
                      Expanded(child: Text('New category', style: labelStyle)),
                    ],
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.fromLTRB(
                    _SortTile.stackPadding,
                    12,
                    _SortTile.stackPadding,
                    12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      disc(52),
                      const SizedBox(height: 8),
                      Text(
                        'New category',
                        textAlign: TextAlign.center,
                        style: labelStyle,
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

sealed class _NewCategoryResult {
  const _NewCategoryResult(this.category);
  final Category category;
}

class _CreatedCategory extends _NewCategoryResult {
  const _CreatedCategory(super.category);
}

class _UseExistingCategory extends _NewCategoryResult {
  const _UseExistingCategory(super.category);
}

class _QuickNewCategorySheet extends ConsumerStatefulWidget {
  const _QuickNewCategorySheet({required this.activeCategories});

  final List<Category> activeCategories;

  @override
  ConsumerState<_QuickNewCategorySheet> createState() =>
      _QuickNewCategorySheetState();
}

class _QuickNewCategorySheetState
    extends ConsumerState<_QuickNewCategorySheet> {
  static const int _maxNameLength = 24;

  late final TextEditingController _nameController;
  late String _colorHex;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _colorHex = pickUnusedCategoryColor(
      widget.activeCategories.map((c) => c.colorHex),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Category? _findDuplicate(String trimmed) {
    if (trimmed.isEmpty) return null;
    final target = trimmed.toLowerCase();
    for (final cat in widget.activeCategories) {
      if (cat.name.trim().toLowerCase() == target) {
        return cat;
      }
    }
    return null;
  }

  bool _isSortable(Category cat) {
    return cat.id != DefaultCategoryIds.notSortedYet &&
        (cat.kind == CategoryKind.spend ||
            cat.kind == CategoryKind.transfer ||
            cat.kind == CategoryKind.cash);
  }

  String _slugify(String name) {
    final cleaned = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty
        ? 'custom_${DateTime.now().millisecondsSinceEpoch}'
        : cleaned;
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (_saving ||
        name.isEmpty ||
        name.length > _maxNameLength ||
        _findDuplicate(name) != null) {
      return;
    }
    setState(() => _saving = true);
    try {
      HapticFeedback.lightImpact();
      final id = 'cat_${const Uuid().v7()}';
      final companion = CategoriesCompanion.insert(
        id: id,
        name: name,
        slug: _slugify(name),
        icon: defaultCustomCategoryIcon,
        colorHex: _colorHex,
        kind: CategoryKind.spend,
        excludeFromTotals: const Value(false),
        isDefault: const Value(false),
        sortOrder: const Value(50),
      );
      await ref.read(databaseProvider).categoryDao.insertCategory(companion);
      final created = Category(
        id: id,
        name: name,
        slug: companion.slug.value,
        icon: defaultCustomCategoryIcon,
        colorHex: _colorHex,
        kind: CategoryKind.spend,
        excludeFromTotals: false,
        isDefault: false,
        sortOrder: 50,
      );
      if (mounted) {
        Navigator.of(context).pop(_CreatedCategory(created));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final trimmed = _nameController.text.trim();
    final duplicate = _findDuplicate(trimmed);
    final isDuplicate = duplicate != null;
    final canSave =
        trimmed.isNotEmpty && trimmed.length <= _maxNameLength && !isDuplicate;

    final previewCategory = Category(
      id: '_preview',
      name: trimmed.isEmpty ? 'New category' : trimmed,
      slug: '_preview',
      icon: defaultCustomCategoryIcon,
      colorHex: _colorHex,
      kind: CategoryKind.spend,
      excludeFromTotals: false,
      isDefault: false,
      sortOrder: 50,
    );

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        key: const ValueKey('sort_new_category_sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WallySheetHeader(
            leading: WallySheetDismissButton(
              label: 'Cancel',
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: 'New category',
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Center(
                    child: CategoryDisc(category: previewCategory, size: 56),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const ValueKey('new_category_name_field'),
                    controller: _nameController,
                    autofocus: true,
                    maxLength: _maxNameLength,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_maxNameLength),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Category name',
                      hintText: 'e.g. Salon',
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) {
                      if (canSave) _save();
                    },
                  ),
                  if (isDuplicate) ...[
                    const SizedBox(height: 8),
                    if (_isSortable(duplicate))
                      TextButton(
                        key: const ValueKey('new_category_use_existing_button'),
                        onPressed: () =>
                            Navigator.of(context)
                                .pop(_UseExistingCategory(duplicate)),
                        style: TextButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          foregroundColor: brand.primaryFill,
                        ),
                        child: Text('Use ${duplicate.name} instead'),
                      )
                    else
                      Text(
                        'A category named ${duplicate.name} already exists',
                        key: const ValueKey('new_category_duplicate_error'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.negative,
                        ),
                      ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Colour',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: semantic.mutedText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final MapEntry(key: hex, value: colorName)
                          in categoryColorPalette.entries)
                        Builder(
                          builder: (context) {
                            final selected =
                                _colorHex.toUpperCase() == hex.toUpperCase();
                            final fill = CategoryColors.resolveFill(
                              hex,
                              theme.brightness,
                            );
                            return Semantics(
                              key: ValueKey('new_category_color_$hex'),
                              button: true,
                              inMutuallyExclusiveGroup: true,
                              selected: selected,
                              label: '$colorName colour',
                              excludeSemantics: true,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _colorHex = hex);
                              },
                              child: Tooltip(
                                message: colorName,
                                child: InkWell(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _colorHex = hex);
                                  },
                                  borderRadius: BorderRadius.circular(24),
                                  child: Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: fill,
                                      shape: BoxShape.circle,
                                      border: selected
                                          ? Border.all(
                                              color:
                                                  theme.colorScheme.onSurface,
                                              width: 3,
                                            )
                                          : null,
                                    ),
                                    child: selected
                                        ? Icon(
                                            Icons.check,
                                            color: discGlyphColor(fill),
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  WallyTactilePress(
                    child: FilledButton(
                      key: const ValueKey('new_category_save_button'),
                      onPressed: _saving || !canSave ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: brand.primaryFill,
                        foregroundColor: brand.onPrimaryFill,
                        shape: const StadiumBorder(),
                        minimumSize: const Size.fromHeight(50),
                      ),
                      child: const Text('Create & sort'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
