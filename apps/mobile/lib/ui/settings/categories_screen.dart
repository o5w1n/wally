import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../providers/app_providers.dart';
import '../../providers/daily_loop_providers.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_card.dart';
import '../shared/wally_motion_widgets.dart';
import '../shared/wally_page_header.dart';
import '../shared/wally_sheet.dart';
import '../theme/wally_theme.dart';

/// Manage categories: add custom categories, edit, or hide (CUS-4, §7.1).
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  bool _isProtectedSystemCategory(Category cat) {
    return cat.id == DefaultCategoryIds.cash ||
        cat.id == DefaultCategoryIds.transfers ||
        cat.id == DefaultCategoryIds.fees ||
        cat.id == DefaultCategoryIds.income ||
        cat.id == DefaultCategoryIds.notSortedYet;
  }

  Future<void> _openCategoryEditor(
    BuildContext context, {
    Category? existing,
  }) async {
    await showWallySheet<void>(
      context: context,
      builder: (_) => _CategoryEditorSheet(
        existing: existing,
        isSystemProtected:
            existing != null && _isProtectedSystemCategory(existing),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories =
        ref.watch(activeCategoriesStreamProvider).asData?.value ??
        const <Category>[];
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);

    Widget row({
      required Key key,
      required Widget leading,
      required String title,
      String? subtitle,
      Color? titleColor,
      required VoidCallback onTap,
    }) {
      return MergeSemantics(
        child: InkWell(
          key: key,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  leading,
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: titleColor,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: semantic.mutedText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, color: semantic.mutedText),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wallyPageOverlayStyle(context),
      child: Scaffold(
        key: const ValueKey('categories_screen'),
        backgroundColor: brand.page,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WallyPageHeader(
              title: 'Categories',
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 32),
                children: [
                  WallyCard(
                    child: Column(
                      children: [
                        for (final cat in categories) ...[
                          row(
                            key: ValueKey('category_row_${cat.id}'),
                            leading: CategoryDisc(category: cat),
                            title: cat.name,
                            // Counted is the default; only the exception is
                            // worth a second line.
                            subtitle: cat.excludeFromTotals
                                ? 'Excluded from totals'
                                : null,
                            onTap: () =>
                                _openCategoryEditor(context, existing: cat),
                          ),
                          const WallyCardDivider(),
                        ],
                        row(
                          key: const ValueKey('add_category_button'),
                          leading: Container(
                            key: const ValueKey('categories_add_row'),
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: brand.ink.withValues(alpha: 0.06),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.add,
                              size: 22,
                              color: brand.primaryFill,
                            ),
                          ),
                          title: 'Add category',
                          titleColor: brand.primaryFill,
                          onTap: () => _openCategoryEditor(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryEditorSheet extends ConsumerStatefulWidget {
  const _CategoryEditorSheet({this.existing, required this.isSystemProtected});

  final Category? existing;
  final bool isSystemProtected;

  @override
  ConsumerState<_CategoryEditorSheet> createState() =>
      _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends ConsumerState<_CategoryEditorSheet> {
  /// Icon name to the label TalkBack reads (A11Y-2).
  static const Map<String, String> _iconChoices = {
    'shopping_basket': 'Basket',
    'directions_car': 'Car',
    'bolt': 'Lightning bolt',
    'restaurant': 'Plate and cutlery',
    'shopping_bag': 'Shopping bag',
    'local_cafe': 'Cup',
    'school': 'School',
    'pets': 'Paw',
    'flight': 'Plane',
    'fitness_center': 'Dumbbell',
    'savings': 'Piggy bank',
    'category': 'Shapes',
  };

  /// Swatch hex to the colour name TalkBack reads (A11Y-2, CON-4 non-coral).
  static const Map<String, String> _colorChoices = {
    '#10B981': 'Green',
    '#044035': 'Deep green',
    '#F4B942': 'Gold',
    '#3B8296': 'Ocean',
    '#8E6BBF': 'Lavender',
    '#C9956B': 'Sand',
    '#0D9488': 'Teal',
    '#64748B': 'Slate',
  };

  late final TextEditingController _nameController;
  late String _icon;
  late String _colorHex;
  late bool _excludeFromTotals;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _icon = existing?.icon ?? 'category';
    _colorHex = existing?.colorHex ?? '#10B981';
    _excludeFromTotals = existing?.excludeFromTotals ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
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
    if (_saving || name.isEmpty) return;
    setState(() => _saving = true);
    try {
      HapticFeedback.lightImpact();
      final dao = ref.read(databaseProvider).categoryDao;
      final existing = widget.existing;
      if (existing == null) {
        final id = 'cat_${const Uuid().v7()}';
        await dao.insertCategory(
          CategoriesCompanion.insert(
            id: id,
            name: name,
            slug: _slugify(name),
            icon: _icon,
            colorHex: _colorHex,
            kind: CategoryKind.spend,
            excludeFromTotals: Value(_excludeFromTotals),
            isDefault: const Value(false),
            sortOrder: const Value(50),
          ),
        );
      } else {
        await dao.updateCategory(
          existing.id,
          CategoriesCompanion(
            name: Value(name),
            icon: Value(_icon),
            colorHex: Value(_colorHex),
            excludeFromTotals: Value(_excludeFromTotals),
          ),
        );
      }
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteCategory() async {
    final existing = widget.existing;
    if (_saving || existing == null || widget.isSystemProtected) return;
    setState(() => _saving = true);
    try {
      final now = ref.read(clockProvider)().millisecondsSinceEpoch;
      await ref
          .read(databaseProvider)
          .categoryDao
          .softDeleteCategory(existing.id, now);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final name = _nameController.text.trim();
    final canSave = name.isNotEmpty;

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
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Cancel'),
                ),
                Text(
                  widget.existing == null ? 'New category' : 'Edit category',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('category_name_field'),
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Category name',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            Text(
              'Icon',
              style: theme.textTheme.labelLarge?.copyWith(
                color: semantic.mutedText,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final MapEntry(key: iconName, value: label)
                    in _iconChoices.entries)
                  ChoiceChip(
                    key: ValueKey('category_icon_$iconName'),
                    tooltip: label,
                    label: Icon(
                      categoryIconData(iconName),
                      size: 20,
                      semanticLabel: '$label icon',
                    ),
                    selected: _icon == iconName,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _icon = iconName);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Colour',
              style: theme.textTheme.labelLarge?.copyWith(
                color: semantic.mutedText,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final MapEntry(key: hex, value: colorName)
                    in _colorChoices.entries)
                  Semantics(
                    key: ValueKey('category_color_$hex'),
                    button: true,
                    inMutuallyExclusiveGroup: true,
                    selected: _colorHex.toUpperCase() == hex.toUpperCase(),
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
                            color: parseHexColor(hex),
                            shape: BoxShape.circle,
                            border: _colorHex.toUpperCase() == hex.toUpperCase()
                                ? Border.all(
                                    color: theme.colorScheme.onSurface,
                                    width: 3,
                                  )
                                : null,
                          ),
                          child: _colorHex.toUpperCase() == hex.toUpperCase()
                              ? const Icon(Icons.check, color: Colors.white)
                              : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Count in totals'),
              subtitle: const Text(
                'Turn off to exclude this category from spending totals',
              ),
              value: !_excludeFromTotals,
              onChanged: (val) {
                HapticFeedback.selectionClick();
                setState(() => _excludeFromTotals = !val);
              },
            ),
            if (!canSave) ...[
              const SizedBox(height: 6),
              Text(
                'Enter a category name',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: semantic.mutedText,
                ),
              ),
            ],
            const SizedBox(height: 16),
            WallyTactilePress(
              child: FilledButton(
                key: const ValueKey('category_save_button'),
                onPressed: _saving || !canSave ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: brand.primaryFill,
                  foregroundColor: brand.onPrimaryFill,
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(50),
                ),
                child: Text(
                  widget.existing == null ? 'Create category' : 'Save category',
                ),
              ),
            ),
            if (widget.existing != null && !widget.isSystemProtected) ...[
              const SizedBox(height: 16),
              TextButton.icon(
                key: const ValueKey('category_delete_button'),
                onPressed: _saving ? null : _deleteCategory,
                style: TextButton.styleFrom(
                  foregroundColor: semantic.negative,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Hide category'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
