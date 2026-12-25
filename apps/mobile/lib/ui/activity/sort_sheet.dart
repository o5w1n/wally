import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/display_name.dart';
import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../domain/categoriser.dart';
import '../../domain/sort_service.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/wally_sheet.dart';
import '../theme/wally_theme.dart';
import '../today/today_hero.dart';
import 'new_category_sheet.dart';
import 'sort_category_grid.dart';
import 'sort_payment_card.dart';

/// Opens the sort sheet for [txn] (FR-11, FR-12c, VIS-4, CLO-2, REV-1).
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
  // The latest sort or deleted category, so closing the sheet at any point
  // still offers Undo.
  _LastSort? lastSort;

  await showWallySheet<void>(
    context: context,
    backgroundColor: todayHeroFillColor(Theme.of(context).brightness),
    builder: (_) => _SortSheet(
      first: txn,
      queueLength: queueLength,
      openedFromNotification: openedFromNotification,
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

typedef _LastSort = ({UndoToken token, String message});

/// A sorted card on its way to its category, in the sheet's coordinates.
typedef _Flight = ({Transaction txn, int position, Rect from, Offset to});

/// One payment on a card, and a category to tap. Working through the queue,
/// the same person's sends come first, then the newest. The snackbar sits
/// behind the sheet, so Undo lives in here until the sheet closes.
class _SortSheet extends ConsumerStatefulWidget {
  const _SortSheet({
    required this.first,
    required this.queueLength,
    required this.openedFromNotification,
    required this.onLastSortChanged,
  });

  final Transaction first;

  /// Null for a single send, such as one opened from its notification.
  final int? queueLength;
  final bool openedFromNotification;
  final ValueChanged<_LastSort?> onLastSortChanged;

  @override
  ConsumerState<_SortSheet> createState() => _SortSheetState();
}

class _SortSheetState extends ConsumerState<_SortSheet> {
  final _sheetKey = GlobalKey();
  final _cardKey = GlobalKey();
  final _deleteNoticeKey = GlobalKey();
  final _scrollController = ScrollController();

  late Transaction _txn = widget.first;
  late int _left = widget.queueLength ?? 1;
  late int _total = _left;
  final Set<String> _skipped = {};
  _LastSort? _last;
  Transaction? _lastTxn;
  bool _stale = false;
  bool _sortedAny = false;
  bool _busy = false;
  _Flight? _flight;

  /// Counts the sends shown, so late answers about an earlier one are dropped.
  int _stop = 0;
  List<String> _suggestedIds = const [];

  /// Null until counted.
  int? _pastCount;
  bool _always = false;

  /// Tapping a category deletes it instead of sorting into it.
  bool _deleting = false;
  _LastSort? _lastDeleted;
  StreamSubscription<Transaction?>? _txnWatchSub;

  bool _closed = false;

  bool get _isRun => widget.queueLength != null;

  /// Of this send in the run, from 0.
  int get _position => _total - _left;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _txnWatchSub?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  /// Looks up what the sheet says about [_txn], and watches for it being
  /// sorted or deleted somewhere else, such as from its notification.
  Future<void> _prepare() async {
    final txn = _txn;
    final stop = _stop;
    unawaited(_txnWatchSub?.cancel());
    _txnWatchSub = txn.categoryId != DefaultCategoryIds.notSortedYet
        ? null
        : ref.read(databaseProvider).transactionDao.watchById(txn.id).listen((
            latest,
          ) {
            if (!mounted || _busy || stop != _stop) return;
            if (latest == null ||
                latest.deletedAt != null ||
                latest.categoryId != DefaultCategoryIds.notSortedYet) {
              _onGone();
            }
          });

    final service = ref.read(sortServiceProvider);
    final suggested = await service.suggestedCategoryIds(txn);
    final pastCount = await service.countUneditedForCounterparty(txn);
    if (!mounted || stop != _stop) return;
    setState(() {
      _suggestedIds = suggested;
      _pastCount = pastCount;
    });
  }

  void _show(Transaction txn, {required int left}) {
    setState(() {
      _txn = txn;
      _left = left;
      _total = math.max(_total, left);
      _stop++;
      _always = false;
      _suggestedIds = const [];
      _pastCount = null;
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _prepare();
  }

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

  bool get _hasCounterparty =>
      Categoriser.normalizeId(_txn.counterpartyId) != null ||
      Categoriser.normalizeName(_txn.counterpartyName) != null;

  String get _counterpartyLabel {
    final name = _txn.counterpartyName?.trim() ?? '';
    return name.isNotEmpty
        ? displayName(name)
        : _txn.counterpartyId?.trim() ?? '';
  }

  /// Runs [action] unless another one is still going.
  Future<void> _whileBusy(Future<void> Function() action) async {
    if (_busy || _closed) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _moveOn() async {
    final queue = await _queue();
    if (!mounted) return;
    final next = queue.where(_samePerson).firstOrNull ?? queue.firstOrNull;
    if (next == null) {
      _close();
    } else {
      _show(next, left: queue.length);
    }
  }

  /// Closes this sheet and anything open on top of it, once. The sheet is
  /// still mounted while it slides away, however it was dismissed, and another
  /// pop then would take the screen under it too.
  void _close() {
    final route = ModalRoute.of(context);
    if (_closed || route == null || !route.isActive) return;
    _closed = true;
    Navigator.of(context)
      ..popUntil((r) => r == route)
      ..pop();
  }

  void _onGone() {
    if (_isRun) {
      _whileBusy(_moveOn);
    } else {
      _close();
    }
  }

  void _onSkip() => _whileBusy(() {
    _skipped.add(_txn.id);
    return _moveOn();
  });

  Future<void> _onTapCategory(
    Category cat, [
    BuildContext? tile,
  ]) => _whileBusy(() async {
    HapticFeedback.lightImpact();
    final txn = _txn;
    final always = _always && _hasCounterparty;
    final token = await ref
        .read(sortServiceProvider)
        .sort(txn.id, cat.id, saveRule: always);
    unawaited(
      ref
          .read(smsBridgeProvider)
          .cancelToSortNotification(txn.id)
          .catchError((_) {}),
    );
    if (!mounted) return;

    final moved = token.snapshots.length - 1;
    final sort = (
      token: token,
      message: token.movedByReference > 0
          // Some went where their own reference said.
          ? '$moved past ${moved == 1 ? 'send' : 'sends'} sorted too'
          : moved > 0
          ? '$moved past ${moved == 1 ? 'send' : 'sends'} moved to ${cat.name}'
          : always
          ? 'Always using ${cat.name} for $_counterpartyLabel'
          : 'Sorted as ${cat.name}',
    );
    widget.onLastSortChanged(sort);
    if (!_isRun) {
      _close();
      return;
    }
    _last = sort;
    _lastTxn = txn;
    _stale = false;
    _sortedAny = true;
    if (tile != null && tile.mounted) _flight = _flightTo(tile);
    await _moveOn();
    // The grid stays put, so the second half of a double tap would sort the
    // next send. It waits for that card to arrive.
    if (!_closed) await Future<void>.delayed(WallyMotion.standard);
  });

  /// Shows where the payment went (CHR-3). Null with reduced motion.
  _Flight? _flightTo(BuildContext tile) {
    final sheet = _sheetKey.currentContext?.findRenderObject();
    final card = _cardKey.currentContext?.findRenderObject();
    final target = tile.findRenderObject();
    if (MediaQuery.disableAnimationsOf(context) ||
        sheet is! RenderBox ||
        card is! RenderBox ||
        target is! RenderBox) {
      return null;
    }
    return (
      txn: _txn,
      position: _position,
      from: card.localToGlobal(Offset.zero, ancestor: sheet) & card.size,
      to: target.localToGlobal(
        target.size.center(Offset.zero),
        ancestor: sheet,
      ),
    );
  }

  Future<void> _onUndo() => _whileBusy(() async {
    final last = _last;
    final lastTxn = _lastTxn;
    if (last == null || lastTxn == null) return;
    final result = await ref.read(sortServiceProvider).undo(last.token);
    final queue = await _queue();
    if (!mounted) return;
    widget.onLastSortChanged(null);
    setState(() {
      _last = null;
      _stale = result == UndoResult.stale;
    });
    if (_stale) return;
    _show(
      queue.where((t) => t.id == lastTxn.id).firstOrNull ?? _txn,
      left: queue.length,
    );
  });

  void _setDeleting(bool on) {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _deleting = on;
      _lastDeleted = null;
    });
  }

  Future<void> _onDeleteCategory(Category cat) => _whileBusy(() async {
    HapticFeedback.lightImpact();
    final token = await ref.read(sortServiceProvider).deleteCategory(cat.id);
    if (!mounted) return;
    final deleted = (token: token, message: '${cat.name} deleted');
    widget.onLastSortChanged(deleted);
    setState(() => _lastDeleted = deleted);
    // Undo is above the grid, which may be scrolled past it.
    final notice = _deleteNoticeKey.currentContext;
    if (notice == null || !notice.mounted) return;
    await Scrollable.ensureVisible(
      notice,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : WallyMotion.standard,
      curve: WallyMotion.easeOut,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  });

  Future<void> _onUndoDelete() => _whileBusy(() async {
    final deleted = _lastDeleted;
    if (deleted == null) return;
    await ref.read(sortServiceProvider).undo(deleted.token);
    if (!mounted) return;
    widget.onLastSortChanged(_last);
    setState(() => _lastDeleted = null);
  });

  Future<void> _onNewCategory(List<Category> activeCategories) async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    final stop = _stop;
    final category = await showNewCategorySheet(
      context,
      activeCategories: activeCategories,
    );
    // The send it was for may have been sorted from its notification.
    if (!mounted || category == null || stop != _stop) return;
    await _onTapCategory(category);
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final fill = todayHeroFillColor(base.brightness);
    final heroTheme = todayHeroTheme(base);
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final blur = appState?.balanceBlur ?? false;
    final nowUtc = ref.watch(clockProvider)();
    final categories =
        ref.watch(activeCategoriesStreamProvider).asData?.value ??
        const <Category>[];
    final flight = _flight;

    final top = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: WallySheetHeader(
            leading: WallySheetDismissButton(
              // Each tap saves, so after the first there's nothing to cancel.
              label: _sortedAny ? 'Done' : 'Cancel',
              onPressed: _close,
            ),
            title: _isRun ? '${_position + 1} of $_total' : 'To sort',
            trailing: _isRun
                ? TextButton(
                    key: const ValueKey('sort_run_skip'),
                    onPressed: _onSkip,
                    style: TextButton.styleFrom(
                      foregroundColor: heroTheme.colorScheme.onSurface,
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      alignment: AlignmentDirectional.centerEnd,
                    ),
                    child: const Text('Skip'),
                  )
                : null,
          ),
        ),
        if (_isRun) _RunProgress(value: (_position + 1) / math.max(_total, 1)),
      ],
    );

    final card = Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: SortCardPile(
        // As many cards behind as there are sends to come, up to two.
        behind: _isRun ? math.min(_left - 1, 2) : 0,
        position: _position,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(_stop),
          tween: Tween(begin: _stop == 0 ? 1 : 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : WallyMotion.standard,
          curve: WallyMotion.easeOut,
          builder: (context, t, child) => Opacity(
            opacity: t,
            child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
          ),
          child: SortPaymentCard(
            key: _cardKey,
            txn: _txn,
            position: _position,
            nowUtc: nowUtc,
            blur: blur,
          ),
        ),
      ),
    );

    return Stack(
      key: _sheetKey,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Its own fill as well as the sheet's, which is set once: the phone
            // can turn dark while this is open.
            ColoredBox(
              color: fill,
              child: Theme(data: heroTheme, child: top),
            ),
            Expanded(
              child: Material(
                color: brand.raisedSurface,
                // A group of its own, so a tile half scrolled under the header
                // is known to be at this area's edge.
                child: Semantics(
                  container: true,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ColoredBox(
                          color: fill,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              card,
                              Theme(
                                data: heroTheme,
                                child: _underCard(appState),
                              ),
                            ],
                          ),
                        ),
                        _choices(categories),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (flight != null)
          _FlyingCard(
            key: ValueKey(flight),
            flight: flight,
            nowUtc: nowUtc,
            blur: blur,
            onLanded: () => setState(() => _flight = null),
          ),
      ],
    );
  }

  /// What happened to the send before this one, with a way back. Its room is
  /// kept even when there's nothing to say, so the grid never moves.
  Widget _underCard(AppStateData? appState) {
    final last = _last;
    if (!_isRun) {
      final showHint =
          widget.openedFromNotification &&
          !(appState?.notificationSortUsed ?? false);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: showHint
            ? const Text(
                'Next time, tap a category right in the notification',
                key: ValueKey('sort_notification_hint'),
                textAlign: TextAlign.center,
              )
            : null,
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: last != null
          ? _RunNotice(message: last.message, onUndo: _onUndo)
          : _stale
          ? const _RunNotice(
              message: 'This transaction changed. Edit it in Activity',
            )
          : null,
    );
  }

  Widget _choices(List<Category> categories) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final past = _pastCount;
    final oneLine = MediaQuery.textScalerOf(context).scale(1) < 1.5;
    final action = TextButton.styleFrom(
      foregroundColor: WallyTheme.brandOf(context).primaryFill,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 8),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        24 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_deleting)
            _DeleteNotice(
              key: _deleteNoticeKey,
              message: _lastDeleted?.message,
              onUndo: _onUndoDelete,
            )
          else if (_hasCounterparty)
            SwitchListTile(
              key: const ValueKey('sort_always_switch'),
              contentPadding: EdgeInsets.zero,
              value: _always,
              onChanged: (on) {
                HapticFeedback.selectionClick();
                setState(() => _always = on);
              },
              title: Text(
                'Always for $_counterpartyLabel',
                maxLines: oneLine ? 1 : null,
                overflow: oneLine ? TextOverflow.ellipsis : null,
                style: theme.textTheme.titleSmall,
              ),
              subtitle: Text(
                switch (past) {
                  null => '',
                  0 => 'Future sends will sort themselves',
                  _ =>
                    '${_always ? 'Also moves' : 'Would also move'} $past past '
                        '${past == 1 ? 'send' : 'sends'}',
                },
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: semantic.mutedText,
                ),
              ),
            )
          else if (_isRun)
            // As tall as the switch, so the grid stays where it was.
            const SizedBox(height: 72),
          // Above the grid, so it's on screen without scrolling.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _deleting ? 'Tap one to delete it' : 'Pick a category',
                style: theme.textTheme.titleSmall,
              ),
              if (_deleting)
                TextButton(
                  key: const ValueKey('sort_delete_category_done'),
                  onPressed: () => _setDeleting(false),
                  style: action,
                  child: const Text('Done'),
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: TextButton.icon(
                        key: const ValueKey('sort_new_category_tile'),
                        onPressed: () => _onNewCategory(categories),
                        style: action,
                        icon: const Icon(Icons.add),
                        label: const Text('New category'),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('sort_delete_category_button'),
                      tooltip: 'Delete a category',
                      onPressed: () => _setDeleting(true),
                      color: semantic.mutedText,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
            ],
          ),
          SortCategoryGrid(
            categories: [
              for (final c in categories)
                if (c.id != DefaultCategoryIds.notSortedYet &&
                    (c.kind == CategoryKind.spend ||
                        c.kind == CategoryKind.transfer ||
                        c.kind == CategoryKind.cash))
                  c,
            ],
            suggestedIds: _suggestedIds,
            deleting: _deleting,
            onTap: _deleting
                ? (category, _) => _onDeleteCategory(category)
                : _onTapCategory,
          ),
        ],
      ),
    );
  }
}

/// Says what deleting does, then what was deleted, with a way back. It stands
/// where the "Always" switch was and is as tall, so the grid stays put.
class _DeleteNotice extends StatelessWidget {
  const _DeleteNotice({super.key, required this.message, required this.onUndo});

  /// Null until something is deleted.
  final String? message;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = this.message;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                message ?? 'Payments already sorted into it keep its name.',
                style: message == null
                    ? theme.textTheme.bodyMedium?.copyWith(
                        color: WallyTheme.semanticOf(context).mutedText,
                      )
                    : theme.textTheme.bodyMedium,
              ),
            ),
          ),
          if (message != null)
            TextButton(
              key: const ValueKey('sort_delete_category_undo'),
              onPressed: onUndo,
              style: TextButton.styleFrom(
                foregroundColor: WallyTheme.brandOf(context).primaryFill,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text('Undo'),
            ),
        ],
      ),
    );
  }
}

/// How far through the queue this is. The title says the same in words.
class _RunProgress extends StatelessWidget {
  const _RunProgress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : WallyMotion.standard,
          curve: WallyMotion.easeOut,
          builder: (context, value, _) => LinearProgressIndicator(
            value: value,
            minHeight: 4,
            borderRadius: BorderRadius.circular(2),
            backgroundColor: ink.withValues(alpha: 0.22),
            // Butter fades into the bright green of dark mode.
            color: theme.brightness == Brightness.dark
                ? ink
                : WallyTheme.brandOf(context).butter,
          ),
        ),
      ),
    );
  }
}

class _RunNotice extends StatelessWidget {
  const _RunNotice({required this.message, this.onUndo});

  final String message;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(message, style: theme.textTheme.bodyMedium),
            ),
          ),
          if (onUndo != null)
            TextButton(
              key: const ValueKey('sort_run_undo'),
              onPressed: onUndo,
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text('Undo'),
            ),
        ],
      ),
    );
  }
}

/// The card just sorted, shrinking into the category it went to while the next
/// one is already there to sort.
class _FlyingCard extends StatelessWidget {
  const _FlyingCard({
    super.key,
    required this.flight,
    required this.nowUtc,
    required this.blur,
    required this.onLanded,
  });

  final _Flight flight;
  final DateTime nowUtc;
  final bool blur;
  final VoidCallback onLanded;

  @override
  Widget build(BuildContext context) {
    final path = flight.to - flight.from.center;
    return Positioned.fromRect(
      rect: flight.from,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: WallyMotion.slow,
            curve: WallyMotion.easeOut,
            onEnd: onLanded,
            builder: (context, t, child) => Transform.translate(
              offset: path * t,
              child: Transform.scale(
                scale: 1 - 0.88 * t,
                child: Opacity(
                  opacity: math.min(1, (1 - t) * 2.5),
                  child: child,
                ),
              ),
            ),
            child: SortPaymentCard(
              flying: true,
              txn: flight.txn,
              position: flight.position,
              nowUtc: nowUtc,
              blur: blur,
            ),
          ),
        ),
      ),
    );
  }
}
