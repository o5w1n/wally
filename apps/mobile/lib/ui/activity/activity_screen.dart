import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../ingest/sms_bridge.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../quick_log/quick_log_sheet.dart';
import '../theme/wally_theme.dart';
import 'redacted_preview_sheet.dart';
import 'sort_sheet.dart';
import 'transaction_detail_sheet.dart';

enum _DirectionFilter { all, outflow, inflow }

/// Activity ledger screen with All, To Sort, and Unrecognised tabs (VIS-2, FR-09, FR-11).
class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({
    super.key,
    this.initialTab = 'all',
  });

  final String initialTab;

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchController = TextEditingController();
  _DirectionFilter _directionFilter = _DirectionFilter.all;
  String? _selectedCategoryId;

  int _tabIndexFor(String tab) {
    return switch (tab) {
      'to_sort' => 1,
      'unrecognised' => 2,
      _ => 0,
    };
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: _tabIndexFor(widget.initialTab),
    );
  }

  @override
  void didUpdateWidget(covariant ActivityScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      final target = _tabIndexFor(widget.initialTab);
      if (_tabController.index != target) {
        _tabController.animateTo(target);
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateStreamProvider).asData?.value;
    final scanState = ref.watch(scanProgressProvider);
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final unrecognisedAsync = ref.watch(unrecognisedListProvider);
    final categories =
        ref.watch(activeCategoriesStreamProvider).asData?.value ??
            const <Category>[];
    final toSortCount = ref.watch(toSortCountProvider).asData?.value ?? 0;
    final unrecognised =
        unrecognisedAsync.asData?.value ?? const <RawMessage>[];
    final unrecognisedCount = unrecognised.length;

    return Scaffold(
      key: const ValueKey('activity_screen'),
      appBar: AppBar(
        title: const Text('Activity'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(88),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ActivityCaptureBar(
                permissionState: appState?.smsPermissionState,
                scanState: scanState,
              ),
              TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.center,
                labelPadding: const EdgeInsets.symmetric(horizontal: 14),
                tabs: [
                  const Tab(text: 'All'),
                  Tab(
                    text: toSortCount > 0 ? 'To Sort ($toSortCount)' : 'To Sort',
                  ),
                  Tab(
                    text: unrecognisedCount > 0
                        ? 'Unrecognised ($unrecognisedCount)'
                        : 'Unrecognised',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _AllTransactionsTab(
            transactionsAsync: transactionsAsync,
            categories: categories,
            searchController: _searchController,
            directionFilter: _directionFilter,
            selectedCategoryId: _selectedCategoryId,
            blur: appState?.balanceBlur ?? false,
            onSearchChanged: () => setState(() {}),
            onDirectionChanged: (f) => setState(() => _directionFilter = f),
            onCategoryChanged: (id) => setState(() => _selectedCategoryId = id),
          ),
          _ToSortTab(
            transactionsAsync: transactionsAsync,
            blur: appState?.balanceBlur ?? false,
          ),
          _UnrecognisedTab(unrecognised: unrecognised),
        ],
      ),
    );
  }
}

class _ActivityCaptureBar extends ConsumerWidget {
  const _ActivityCaptureBar({
    required this.permissionState,
    required this.scanState,
  });

  final SmsPermissionState? permissionState;
  final ScanProgressState scanState;

  Future<void> _onTapEnable(BuildContext context, WidgetRef ref) async {
    final bridge = ref.read(smsBridgeProvider);
    final dao = ref.read(databaseProvider).appStateDao;
    if (permissionState == SmsPermissionState.revoked) {
      await bridge.openAppSettings();
      if (!context.mounted) return;
      if (await bridge.checkPermission()) {
        await dao.setSmsPermissionState(SmsPermissionState.granted);
        if (context.mounted) {
          await ref.read(scanProgressProvider.notifier).runCatchUp();
        }
      }
      return;
    }
    final outcome = await bridge.requestPermission();
    if (!context.mounted) return;
    switch (outcome) {
      case PermissionRequestOutcome.granted:
        await dao.setSmsPermissionState(SmsPermissionState.granted);
        if (context.mounted) {
          await ref.read(scanProgressProvider.notifier).runCatchUp();
        }
      case PermissionRequestOutcome.restricted:
        await dao.setSmsPermissionState(SmsPermissionState.restricted);
        await bridge.openAppSettings();
      case PermissionRequestOutcome.denied:
        await dao.setSmsPermissionState(SmsPermissionState.denied);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);

    if (scanState.isScanning) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
        child: Text(
          'Reading messages: ${scanState.done} of ${scanState.total}',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    if (permissionState != SmsPermissionState.granted) {
      return InkWell(
        onTap: () => _onTapEnable(context, ref),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: semantic.warningContainer,
          child: Text(
            'Capture off: tap to turn on',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.onWarningContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        'Up to date',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: semantic.mutedText,
        ),
      ),
    );
  }
}

class _AllTransactionsTab extends ConsumerWidget {
  const _AllTransactionsTab({
    required this.transactionsAsync,
    required this.categories,
    required this.searchController,
    required this.directionFilter,
    required this.selectedCategoryId,
    required this.blur,
    required this.onSearchChanged,
    required this.onDirectionChanged,
    required this.onCategoryChanged,
  });

  final AsyncValue<List<TransactionWithCategory>> transactionsAsync;
  final List<Category> categories;
  final TextEditingController searchController;
  final _DirectionFilter directionFilter;
  final String? selectedCategoryId;
  final bool blur;
  final VoidCallback onSearchChanged;
  final ValueChanged<_DirectionFilter> onDirectionChanged;
  final ValueChanged<String?> onCategoryChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final nowUtc = ref.watch(clockProvider)();

    if (transactionsAsync.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load your saved transactions. Reopen the app or try again.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    }

    final allRows =
        transactionsAsync.asData?.value ?? const <TransactionWithCategory>[];
    final query = searchController.text.trim().toLowerCase();

    final filtered = allRows.where((item) {
      final txn = item.transaction;
      if (directionFilter == _DirectionFilter.outflow &&
          txn.direction != Direction.outflow) {
        return false;
      }
      if (directionFilter == _DirectionFilter.inflow &&
          txn.direction != Direction.inflow) {
        return false;
      }
      if (selectedCategoryId != null && txn.categoryId != selectedCategoryId) {
        return false;
      }
      if (query.isNotEmpty) {
        final haystacks = [
          txn.counterpartyName,
          txn.counterpartyId,
          txn.reference,
          txn.note,
          item.category.name,
        ];
        final matched = haystacks.any(
          (h) => h != null && h.toLowerCase().contains(query),
        );
        if (!matched) return false;
      }
      return true;
    }).toList();

    final entries = <_ActivityEntry>[];
    String? lastDayKey;
    for (final item in filtered) {
      final key = AccraTime.accraDayKey(item.transaction.occurredAt);
      if (key != lastDayKey) {
        lastDayKey = key;
        entries.add(
          _ActivityDayHeader(
            AccraTime.formatDayHeader(
              item.transaction.occurredAt,
              nowUtc: nowUtc,
            ),
          ),
        );
      }
      entries.add(_ActivityTxnEntry(item));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('activity_search_field'),
                controller: searchController,
                onChanged: (_) => onSearchChanged(),
                decoration: InputDecoration(
                  hintText: 'Search name, note, or reference',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            searchController.clear();
                            onSearchChanged();
                          },
                          icon: const Icon(Icons.close),
                        )
                      : null,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: directionFilter == _DirectionFilter.all &&
                          selectedCategoryId == null,
                      onSelected: (_) {
                        onDirectionChanged(_DirectionFilter.all);
                        onCategoryChanged(null);
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Money Out'),
                      selected: directionFilter == _DirectionFilter.outflow,
                      onSelected: (_) => onDirectionChanged(
                        directionFilter == _DirectionFilter.outflow
                            ? _DirectionFilter.all
                            : _DirectionFilter.outflow,
                      ),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Money In'),
                      selected: directionFilter == _DirectionFilter.inflow,
                      onSelected: (_) => onDirectionChanged(
                        directionFilter == _DirectionFilter.inflow
                            ? _DirectionFilter.all
                            : _DirectionFilter.inflow,
                      ),
                    ),
                    for (final cat in categories) ...[
                      const SizedBox(width: 8),
                      FilterChip(
                        label: Text(cat.name),
                        selected: selectedCategoryId == cat.id,
                        onSelected: (selected) =>
                            onCategoryChanged(selected ? cat.id : null),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          allRows.isEmpty
                              ? 'No transactions yet. MoMo alerts appear here automatically, or you can log cash spending.'
                              : 'No transactions match your filter.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: semantic.mutedText,
                          ),
                        ),
                        if (allRows.isEmpty) ...[
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => showQuickLogSheet(context),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(160, 48),
                            ),
                            child: const Text('Quick-log spending'),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return switch (entry) {
                      _ActivityDayHeader(:final title) => Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                          child: Text(
                            title,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: semantic.mutedText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      _ActivityTxnEntry(:final item) => _TransactionRowTile(
                          item: item,
                          blur: blur,
                          nowUtc: nowUtc,
                          onTap: () => showTransactionDetailSheet(
                            context,
                            item: item,
                          ),
                        ),
                    };
                  },
                ),
        ),
      ],
    );
  }
}

class _ToSortTab extends ConsumerWidget {
  const _ToSortTab({
    required this.transactionsAsync,
    required this.blur,
  });

  final AsyncValue<List<TransactionWithCategory>> transactionsAsync;
  final bool blur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final nowUtc = ref.watch(clockProvider)();
    final allRows =
        transactionsAsync.asData?.value ?? const <TransactionWithCategory>[];
    final toSort = allRows
        .where((item) => item.category.id == DefaultCategoryIds.notSortedYet)
        .toList();

    if (toSort.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Nothing to sort. Wally will ask when a new send arrives',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: semantic.mutedText,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: toSort.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final item = toSort[index];
        return _TransactionRowTile(
          item: item,
          blur: blur,
          nowUtc: nowUtc,
          trailingHint: 'Tap to sort',
          onTap: () => showSortSheet(context, txn: item.transaction),
        );
      },
    );
  }
}

class _UnrecognisedTab extends ConsumerWidget {
  const _UnrecognisedTab({required this.unrecognised});

  final List<RawMessage> unrecognised;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);

    if (unrecognised.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No unrecognised MoMo messages. Anything Wally cannot parse yet appears here so you can share a redacted sample.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: semantic.mutedText,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: unrecognised.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final raw = unrecognised[index];
        final redacted = AlertRedactor().redact(raw.body);
        return ListTile(
          key: ValueKey('unrecognised_row_${raw.id}'),
          minVerticalPadding: 12,
          leading: CircleAvatar(
            backgroundColor: semantic.warningContainer,
            child: Icon(
              Icons.help_outline,
              color: semantic.onWarningContainer,
            ),
          ),
          title: Text(
            '${raw.sender} · ${AccraTime.formatDateTime(raw.receivedAt)}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            redacted,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showRedactedPreviewSheet(context, raw: raw),
        );
      },
    );
  }
}

class _TransactionRowTile extends StatelessWidget {
  const _TransactionRowTile({
    required this.item,
    required this.blur,
    required this.nowUtc,
    required this.onTap,
    this.trailingHint,
  });

  final TransactionWithCategory item;
  final bool blur;
  final DateTime nowUtc;
  final VoidCallback onTap;
  final String? trailingHint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final txn = item.transaction;
    final cat = item.category;
    final isInflow = txn.direction == Direction.inflow;
    final title = txn.counterpartyName?.trim().isNotEmpty == true
        ? txn.counterpartyName!
        : (txn.note?.trim().isNotEmpty == true
            ? txn.note!
            : (txn.reference?.trim().isNotEmpty == true
                ? txn.reference!
                : cat.name));
    final feeTotal = txn.feePesewas + txn.taxPesewas;
    final catColor = parseHexColor(cat.colorHex);

    return MergeSemantics(
      child: ListTile(
        key: ValueKey('txn_row_${txn.id}'),
        minVerticalPadding: 10,
        leading: CircleAvatar(
          backgroundColor: catColor.withValues(alpha: 0.14),
          child: Icon(categoryIconData(cat.icon), color: catColor),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '${cat.name} · ${AccraTime.formatRelativeDateTime(txn.occurredAt, nowUtc: nowUtc)}'
          '${trailingHint != null ? ' · $trailingHint' : ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: semantic.mutedText,
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            WallyMoneyText(
              isInflow ? txn.amountPesewas : -txn.amountPesewas,
              blurred: blur,
              showSign: true,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: isInflow
                    ? semantic.positive
                    : theme.colorScheme.onSurface,
              ),
            ),
            if (feeTotal > 0)
              Text(
                blur ? 'Fee ••••' : 'Fee ${Money.formatGhs(feeTotal)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: semantic.warning,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

sealed class _ActivityEntry {
  const _ActivityEntry();
}

class _ActivityDayHeader extends _ActivityEntry {
  final String title;
  const _ActivityDayHeader(this.title);
}

class _ActivityTxnEntry extends _ActivityEntry {
  final TransactionWithCategory item;
  const _ActivityTxnEntry(this.item);
}
