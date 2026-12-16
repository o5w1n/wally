import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/wally_database.dart';
import '../shared/wally_motion_widgets.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';
import 'activity_widgets.dart';

/// Opens the direction and category filter modal sheet for Activity.
Future<(ActivityDirectionFilter, String?)?> showActivityFilterSheet(
  BuildContext context, {
  required List<Category> categories,
  required ActivityDirectionFilter initialDirection,
  required String? initialCategoryId,
}) {
  return showModalBottomSheet<(ActivityDirectionFilter, String?)>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: WallyMotion.sheetAnimationStyleOf(context),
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
    final colors = theme.colorScheme;
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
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
                      _direction = ActivityDirectionFilter.all;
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
                _FilterDirectionPill(
                  key: const ValueKey('filter_direction_all'),
                  label: 'All',
                  selected: _direction == ActivityDirectionFilter.all,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _direction = ActivityDirectionFilter.all);
                  },
                ),
                _FilterDirectionPill(
                  key: const ValueKey('filter_direction_outflow'),
                  label: 'Money Out',
                  selected: _direction == ActivityDirectionFilter.outflow,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(
                      () => _direction = ActivityDirectionFilter.outflow,
                    );
                  },
                ),
                _FilterDirectionPill(
                  key: const ValueKey('filter_direction_inflow'),
                  label: 'Money In',
                  selected: _direction == ActivityDirectionFilter.inflow,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _direction = ActivityDirectionFilter.inflow);
                  },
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
              tintColor: brand.subtleTrack.withValues(alpha: 0.45),
              selected: _categoryId == null,
              onTap: () => setState(() => _categoryId = null),
            ),
            for (final cat in widget.categories)
              _FilterCategoryRow(
                key: ValueKey('filter_category_${cat.slug}'),
                label: cat.name,
                icon: categoryIconData(cat.icon),
                iconColor: CategoryColors.resolveIconColor(
                  cat.colorHex,
                  colors.surface,
                  theme.brightness,
                ),
                tintColor: CategoryColors.resolveFill(
                  cat.colorHex,
                  theme.brightness,
                ).withValues(alpha: 0.14),
                selected: _categoryId == cat.id,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(
                    () => _categoryId = _categoryId == cat.id ? null : cat.id,
                  );
                },
              ),
            const SizedBox(height: 16),
            WallyTactilePress(
              child: FilledButton(
                key: const ValueKey('activity_filter_apply_button'),
                onPressed: () =>
                    Navigator.of(context).pop((_direction, _categoryId)),
                style: FilledButton.styleFrom(
                  backgroundColor: brand.primaryFill,
                  foregroundColor: brand.onPrimaryFill,
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text(
                  'Apply filters',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterDirectionPill extends StatelessWidget {
  const _FilterDirectionPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : WallyMotion.filterPill,
          curve: WallyMotion.easeOut,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? brand.primaryFill : brand.stepBadgeBg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: selected ? brand.onPrimaryFill : brand.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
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
                radius: 20,
                backgroundColor: tintColor,
                child: Icon(icon, size: 20, color: iconColor),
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
