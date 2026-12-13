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
import '../shared/transaction_row.dart';
import '../theme/wally_theme.dart';
import 'redacted_preview_sheet.dart';
import 'sort_sheet.dart';
import 'transaction_detail_sheet.dart';

enum _DirectionFilter { all, outflow, inflow }

/// Text scale at which search and filter button stack vertically (A11Y-5).
const double _stackedFilterScale = 1.5;

/// Activity ledger screen with All, To Sort, and Unrecognised tabs (VIS-2, FR-09, FR-11).
class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({
    super.key,
    this.initialTab = 'all',
    this.initialCategoryId,
  });

  final String initialTab;
  final String? initialCategoryId;

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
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

  bool? _reduceMotion;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategoryId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A11Y-4: TabController's duration is fixed at creation, so rebuild it
    // when the system reduced-motion setting changes.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion == _reduceMotion) return;
    final previous = _reduceMotion == null ? null : _tabController;
    _reduceMotion = reduceMotion;
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: previous?.index ?? _tabIndexFor(widget.initialTab),
      animationDuration: reduceMotion ? Duration.zero : null,
    );
    previous?.dispose();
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
    if (oldWidget.initialCategoryId != widget.initialCategoryId) {
      _selectedCategoryId = widget.initialCategoryId;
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
                    text: toSortCount > 0
                        ? 'To Sort ($toSortCount)'
                        : 'To Sort',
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
        style: theme.textTheme.bodyMedium?.copyWith(color: semantic.mutedText),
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

    final dayGroups = <String, List<TransactionWithCategory>>{};
    for (final item in filtered) {
      final key = AccraTime.accraDayKey(item.transaction.occurredAt);
      (dayGroups[key] ??= []).add(item);
    }

    final entries = <_ActivityEntry>[];
    for (final group in dayGroups.values) {
      var dayNet = 0;
      for (final item in group) {
        final txn = item.transaction;
        if (txn.direction == Direction.inflow) {
          dayNet += txn.amountPesewas;
        } else {
          dayNet -= txn.amountPesewas + txn.feePesewas + txn.taxPesewas;
        }
      }
      entries.add(
        _ActivityDayHeader(
          AccraTime.formatDayHeader(
            group.first.transaction.occurredAt,
            nowUtc: nowUtc,
          ),
          dayNet,
        ),
      );
      for (final item in group) {
        entries.add(_ActivityTxnEntry(item));
      }
    }

    final activeFilterCount =
        (directionFilter != _DirectionFilter.all ? 1 : 0) +
        (selectedCategoryId != null ? 1 : 0);
    final selectedCategory = selectedCategoryId == null
        ? null
        : categories.where((c) => c.id == selectedCategoryId).firstOrNull;
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedFilterScale;

    final searchField = TextField(
      key: const ValueKey('activity_search_field'),
      controller: searchController,
      onChanged: (_) => onSearchChanged(),
      decoration: InputDecoration(
        hintText: 'Search name, note, or reference',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: query.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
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
    );

    final filterButton = activeFilterCount > 0
        ? FilledButton.tonalIcon(
            key: const ValueKey('activity_filter_button'),
            onPressed: () => _openFilterSheet(context),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            icon: const Icon(Icons.tune, size: 18),
            label: Text(
              'Filter · $activeFilterCount',
              style: const TextStyle(
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          )
        : OutlinedButton.icon(
            key: const ValueKey('activity_filter_button'),
            onPressed: () => _openFilterSheet(context),
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            icon: const Icon(Icons.tune, size: 18),
            label: const Text('Filter'),
          );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (stacked) ...[
                searchField,
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [filterButton]),
              ] else
                Row(
                  children: [
                    Expanded(child: searchField),
                    const SizedBox(width: 8),
                    filterButton,
                  ],
                ),
              if (activeFilterCount > 0) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (directionFilter != _DirectionFilter.all)
                      OutlinedButton.icon(
                        onPressed: () =>
                            onDirectionChanged(_DirectionFilter.all),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.close, size: 16),
                        label: Text(
                          directionFilter == _DirectionFilter.outflow
                              ? 'Money Out'
                              : 'Money In',
                        ),
                      ),
                    if (selectedCategory != null)
                      OutlinedButton.icon(
                        onPressed: () => onCategoryChanged(null),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.close, size: 16),
                        label: Text(selectedCategory.name),
                      ),
                    TextButton(
                      key: const ValueKey('activity_active_clear_button'),
                      onPressed: () {
                        onDirectionChanged(_DirectionFilter.all);
                        onCategoryChanged(null);
                      },
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ],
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
                        if (allRows.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          TextButton(
                            key: const ValueKey('activity_clear_filters'),
                            onPressed: () {
                              searchController.clear();
                              onDirectionChanged(_DirectionFilter.all);
                              onCategoryChanged(null);
                              onSearchChanged();
                            },
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            child: const Text('Clear filters'),
                          ),
                        ],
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
                      _ActivityDayHeader(:final title, :final netPesewas) =>
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                          child: MergeSemantics(
                            child: SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 2,
                                children: [
                                  Text(
                                    title,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: semantic.mutedText,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (netPesewas != 0)
                                    WallyMoneyText(
                                      netPesewas,
                                      blurred: blur,
                                      showSign: true,
                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(
                                            color: semantic.mutedText,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      _ActivityTxnEntry(:final item) => TransactionRow(
                        key: ValueKey('txn_row_${item.transaction.id}'),
                        showFee: true,
                        item: item,
                        blur: blur,
                        nowUtc: nowUtc,
                        onTap: () =>
                            showTransactionDetailSheet(context, item: item),
                      ),
                    };
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _openFilterSheet(BuildContext context) async {
    final result = await showModalBottomSheet<(_DirectionFilter, String?)>(
      useRootNavigator: true,
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
      builder: (_) => _ActivityFilterSheet(
        categories: categories,
        initialDirection: directionFilter,
        initialCategoryId: selectedCategoryId,
      ),
    );
    if (result == null) return;
    onDirectionChanged(result.$1);
    onCategoryChanged(result.$2);
  }
}

class _ToSortTab extends ConsumerWidget {
  const _ToSortTab({required this.transactionsAsync, required this.blur});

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
      separatorBuilder: (_, _) =>
          const Divider(height: 1, indent: 16, endIndent: 16),
      itemBuilder: (context, index) {
        final item = toSort[index];
        return TransactionRow(
          key: ValueKey('txn_row_${item.transaction.id}'),
          showFee: true,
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
            child: Icon(Icons.help_outline, color: semantic.onWarningContainer),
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

sealed class _ActivityEntry {
  const _ActivityEntry();
}

class _ActivityDayHeader extends _ActivityEntry {
  final String title;
  final int netPesewas;
  const _ActivityDayHeader(this.title, this.netPesewas);
}

class _ActivityTxnEntry extends _ActivityEntry {
  final TransactionWithCategory item;
  const _ActivityTxnEntry(this.item);
}

class _ActivityFilterSheet extends StatefulWidget {
  const _ActivityFilterSheet({
    required this.categories,
    required this.initialDirection,
    required this.initialCategoryId,
  });

  final List<Category> categories;
  final _DirectionFilter initialDirection;
  final String? initialCategoryId;

  @override
  State<_ActivityFilterSheet> createState() => _ActivityFilterSheetState();
}

class _ActivityFilterSheetState extends State<_ActivityFilterSheet> {
  late _DirectionFilter _direction;
  String? _categoryId;

  @override
  void initState() {
    super.initState();
    _direction = widget.initialDirection;
    _categoryId = widget.initialCategoryId;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = WallyTheme.semanticOf(context);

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
                  onPressed: () {
                    setState(() {
                      _direction = _DirectionFilter.all;
                      _categoryId = null;
                    });
                  },
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Reset'),
                ),
                const Spacer(),
                Text(
                  'Filter',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Cancel'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Direction',
              style: theme.textTheme.labelLarge?.copyWith(
                color: semantic.mutedText,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const ValueKey('filter_direction_all'),
                  label: const Text('All'),
                  selected: _direction == _DirectionFilter.all,
                  onSelected: (_) =>
                      setState(() => _direction = _DirectionFilter.all),
                ),
                ChoiceChip(
                  key: const ValueKey('filter_direction_outflow'),
                  label: const Text('Money Out'),
                  selected: _direction == _DirectionFilter.outflow,
                  onSelected: (_) =>
                      setState(() => _direction = _DirectionFilter.outflow),
                ),
                ChoiceChip(
                  key: const ValueKey('filter_direction_inflow'),
                  label: const Text('Money In'),
                  selected: _direction == _DirectionFilter.inflow,
                  onSelected: (_) =>
                      setState(() => _direction = _DirectionFilter.inflow),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Category',
              style: theme.textTheme.labelLarge?.copyWith(
                color: semantic.mutedText,
              ),
            ),
            const SizedBox(height: 8),
            _FilterCategoryRow(
              key: const ValueKey('filter_category_all'),
              label: 'All categories',
              icon: Icons.apps_outlined,
              iconColor: semantic.mutedText,
              tintColor: colors.surfaceContainerHighest,
              selected: _categoryId == null,
              onTap: () => setState(() => _categoryId = null),
            ),
            for (final cat in widget.categories)
              _FilterCategoryRow(
                key: ValueKey('filter_category_${cat.slug}'),
                label: cat.name,
                icon: categoryIconData(cat.icon),
                iconColor: legibleIconColor(
                  parseHexColor(cat.colorHex),
                  colors.surface,
                  theme.brightness,
                ),
                tintColor: parseHexColor(cat.colorHex).withValues(alpha: 0.14),
                selected: _categoryId == cat.id,
                onTap: () => setState(
                  () => _categoryId = _categoryId == cat.id ? null : cat.id,
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('activity_filter_apply_button'),
              onPressed: () =>
                  Navigator.of(context).pop((_direction, _categoryId)),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Apply filters'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterCategoryRow extends StatelessWidget {
  const _FilterCategoryRow({
    super.key,
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.tintColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final Color tintColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: tintColor,
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (selected)
                Icon(Icons.check, color: theme.colorScheme.primary, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
