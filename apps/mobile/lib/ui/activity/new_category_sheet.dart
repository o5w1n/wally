import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/default_categories.dart';
import '../../data/db/tables.dart';
import '../../data/db/wally_database.dart';
import '../../providers/app_providers.dart';
import '../shared/category_icon_picker.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_motion_widgets.dart';
import '../shared/wally_sheet.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';

/// Opens the short new-category form (spec §7.5). Returns the category to sort
/// into: the new one, or an existing one with the same name.
Future<Category?> showNewCategorySheet(
  BuildContext context, {
  required List<Category> activeCategories,
}) => showWallySheet<Category>(
  context: context,
  builder: (_) => _NewCategorySheet(activeCategories: activeCategories),
);

class _NewCategorySheet extends ConsumerStatefulWidget {
  const _NewCategorySheet({required this.activeCategories});

  final List<Category> activeCategories;

  @override
  ConsumerState<_NewCategorySheet> createState() => _NewCategorySheetState();
}

class _NewCategorySheetState extends ConsumerState<_NewCategorySheet> {
  static const int _maxNameLength = 24;

  late final TextEditingController _nameController;
  late String _colorHex;
  String _icon = defaultCustomCategoryIcon;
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
        icon: _icon,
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
        icon: _icon,
        colorHex: _colorHex,
        kind: CategoryKind.spend,
        excludeFromTotals: false,
        isDefault: false,
        sortOrder: 50,
      );
      if (mounted) {
        Navigator.of(context).pop(created);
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
      icon: _icon,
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
                        onPressed: () => Navigator.of(context).pop(duplicate),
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
                    'Icon',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: semantic.mutedText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CategoryIconPicker(
                    keyPrefix: 'new_category_icon_',
                    selected: _icon,
                    onSelected: (icon) => setState(() => _icon = icon),
                  ),
                  const SizedBox(height: 16),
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
