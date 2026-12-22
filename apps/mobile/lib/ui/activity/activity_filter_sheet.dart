import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/wally_database.dart';
import '../shared/category_picker_sheet.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_motion_widgets.dart';
import '../shared/wally_segment_track.dart';
import '../shared/wally_sheet.dart';
import '../theme/wally_theme.dart';
import 'activity_widgets.dart';

/// Opens the direction and category filter modal sheet for Activity.
Future<(ActivityDirectionFilter, String?)?> showActivityFilterSheet(
  BuildContext context, {
  required List<Category> categories,
  required ActivityDirectionFilter initialDirection,
  required String? initialCategoryId,
}) {
  return showWallySheet<(ActivityDirectionFilter, String?)>(
    context: context,
    builder: (_) => _ActivityFilterSheet(
      categories: categories,
      initialDirection: initialDirection,
      initialCategoryId: initialCategoryId,
    ),
  );
}

class _ActivityFilterSheet extends StatefulWidget {
  const _ActivityFilterSheet({
    required this.categories,
    required this.initialDirection,
    required this.initialCategoryId,
  });

  final List<Category> categories;
  final ActivityDirectionFilter initialDirection;
  final String? initialCategoryId;

  @override
  State<_ActivityFilterSheet> createState() => _ActivityFilterSheetState();
}

class _ActivityFilterSheetState extends State<_ActivityFilterSheet> {
  late ActivityDirectionFilter _direction;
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
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final isFiltered =
        _direction != ActivityDirectionFilter.all || _categoryId != null;

    Widget sectionLabel(String text) => Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: semantic.mutedText,
          fontWeight: FontWeight.w500,
        ),
      ),
    );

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
              label: 'Cancel',
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: 'Filter',
            trailing: TextButton(
              key: const ValueKey('filter_reset_button'),
              onPressed: isFiltered
                  ? () => setState(() {
                      _direction = ActivityDirectionFilter.all;
                      _categoryId = null;
                    })
                  : null,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: EdgeInsets.zero,
                alignment: AlignmentDirectional.centerEnd,
              ),
              child: const Text('Reset'),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  WallySegmentTrack<ActivityDirectionFilter>(
                    maxWidth: 360,
                    segments: const [
                      WallySegment(
                        value: ActivityDirectionFilter.all,
                        label: 'All',
                        key: ValueKey('filter_direction_all'),
                      ),
                      WallySegment(
                        value: ActivityDirectionFilter.outflow,
                        label: 'Money out',
                        key: ValueKey('filter_direction_outflow'),
                      ),
                      WallySegment(
                        value: ActivityDirectionFilter.inflow,
                        label: 'Money in',
                        key: ValueKey('filter_direction_inflow'),
                      ),
                    ],
                    selected: _direction,
                    onChanged: (value) => setState(() => _direction = value),
                  ),
                  const SizedBox(height: 24),
                  sectionLabel('Category'),
                  CategoryChoiceRow(
                    key: const ValueKey('filter_category_all'),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: brand.ink.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.apps_outlined,
                        size: 20,
                        color: semantic.mutedText,
                      ),
                    ),
                    label: 'All categories',
                    selected: _categoryId == null,
                    onTap: () => setState(() => _categoryId = null),
                  ),
                  for (final cat in widget.categories)
                    CategoryChoiceRow(
                      key: ValueKey('filter_category_${cat.slug}'),
                      leading: CategoryDisc(category: cat),
                      label: cat.name,
                      selected: _categoryId == cat.id,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(
                          () => _categoryId = _categoryId == cat.id
                              ? null
                              : cat.id,
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
          // Pinned under the list, so Apply never scrolls out of reach.
          const SizedBox(height: 12),
          WallyTactilePress(
            child: FilledButton(
              key: const ValueKey('activity_filter_apply_button'),
              onPressed: () =>
                  Navigator.of(context).pop((_direction, _categoryId)),
              style: FilledButton.styleFrom(
                backgroundColor: brand.primaryFill,
                foregroundColor: brand.onPrimaryFill,
                shape: const StadiumBorder(),
                minimumSize: const Size.fromHeight(52),
              ),
              child: const Text('Apply filters'),
            ),
          ),
        ],
      ),
    );
  }
}
