import 'package:material_ui/material_ui.dart';

import '../../data/db/default_categories.dart';
import '../../data/db/wally_database.dart';
import '../shared/transaction_row.dart';
import '../theme/wally_theme.dart';

/// Every category in the same place each time, so a hand learns where to go.
/// Wally's guesses are tinted where they are instead of moving to the front.
class SortCategoryGrid extends StatelessWidget {
  const SortCategoryGrid({
    super.key,
    required this.categories,
    required this.suggestedIds,
    required this.onTap,
    this.deleting = false,
  });

  final List<Category> categories;
  final List<String> suggestedIds;

  /// A tap deletes instead of sorting. The ones Wally needs are dimmed.
  final bool deleting;

  /// The second argument is the tapped tile.
  final void Function(Category category, BuildContext tile) onTap;

  /// The likeliest answers for a MoMo send first. Anything else follows in the
  /// user's own order.
  static const _order = [
    DefaultCategoryIds.foodMarket,
    DefaultCategoryIds.familyGifts,
    DefaultCategoryIds.transportFuel,
    DefaultCategoryIds.diningOut,
    DefaultCategoryIds.utilitiesBills,
    DefaultCategoryIds.airtimeData,
    DefaultCategoryIds.rentHousing,
    DefaultCategoryIds.healthPharmacy,
    DefaultCategoryIds.shopping,
    DefaultCategoryIds.entertainment,
    DefaultCategoryIds.savingsInvestments,
    DefaultCategoryIds.loanRepayments,
  ];

  /// One word each for the built-in names, so four fit in a row. A category the
  /// user renamed keeps the name they gave it.
  static const _shortNames = {
    'Food & Market': 'Food',
    'Family & Gifts': 'Family',
    'Transport & Fuel': 'Transport',
    'Dining Out': 'Dining',
    'Utilities & Bills': 'Bills',
    'Airtime & Data': 'Airtime',
    'Rent & Housing': 'Rent',
    'Health & Pharmacy': 'Health',
    'Entertainment': 'Fun',
    'Savings & Investments': 'Savings',
    'Loan Repayments': 'Loan',
  };

  static String shortName(Category category) => category.isDefault
      ? _shortNames[category.name] ?? category.name
      : category.name;

  static const double _gap = 4;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final c in categories) c.id: c};
    final ordered = [
      for (final id in _order) ?byId[id],
      ...categories.where((c) => !_order.contains(c.id)),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _columnsFor(context, ordered, constraints.maxWidth);
        final width = (constraints.maxWidth - _gap * (columns - 1)) / columns;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final category in ordered)
              SizedBox(
                width: width,
                child: _SortTile(
                  key: ValueKey('sort_category_${category.slug}'),
                  category: category,
                  suggested: !deleting && suggestedIds.contains(category.id),
                  horizontal: columns == 1,
                  deleting: deleting,
                  onTap:
                      deleting &&
                          DefaultCategoryIds.protected.contains(category.id)
                      ? null
                      : (tile) => onTap(category, tile),
                ),
              ),
          ],
        );
      },
    );
  }

  /// The most columns (up to four) in which every category's longest word fits
  /// on its own line at the current text size. One column means a list.
  int _columnsFor(
    BuildContext context,
    List<Category> categories,
    double width,
  ) {
    final style = _SortTile.labelStyle(Theme.of(context));
    final scaler = MediaQuery.textScalerOf(context);
    var widest = 0.0;
    for (final category in categories) {
      for (final word in shortName(category).split(' ')) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout();
        if (painter.width > widest) widest = painter.width;
        painter.dispose();
      }
    }
    for (var columns = 4; columns > 1; columns--) {
      if ((width - _gap * (columns - 1)) / columns >= widest) return columns;
    }
    return 1;
  }
}

/// A solid category disc over its name.
class _SortTile extends StatelessWidget {
  const _SortTile({
    super.key,
    required this.category,
    required this.suggested,
    required this.horizontal,
    required this.deleting,
    required this.onTap,
  });

  final Category category;
  final bool suggested;
  final bool horizontal;
  final bool deleting;

  /// Null when it can't be tapped.
  final ValueChanged<BuildContext>? onTap;

  static TextStyle? labelStyle(ThemeData theme) => theme.textTheme.bodyMedium
      ?.copyWith(fontWeight: FontWeight.w500, height: 1.25);

  @override
  Widget build(BuildContext context) {
    final style = labelStyle(Theme.of(context));
    final onTap = this.onTap;
    final tap = onTap == null ? null : () => onTap(context);
    final label = Text(
      horizontal ? category.name : SortCategoryGrid.shortName(category),
      textAlign: horizontal ? null : TextAlign.center,
      style: style,
    );
    Widget disc(double size) {
      final disc = CategoryDisc(category: category, size: size);
      if (!deleting) return disc;
      if (tap == null) return Opacity(opacity: 0.38, child: disc);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          disc,
          const PositionedDirectional(top: -4, end: -4, child: _DeleteBadge()),
        ],
      );
    }

    return Semantics(
      button: true,
      enabled: tap != null,
      label: deleting ? 'Delete ${category.name}' : category.name,
      hint: suggested ? 'Suggested' : null,
      onTap: tap,
      excludeSemantics: true,
      child: Material(
        color: suggested
            ? WallyTheme.brandOf(context).ink.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: horizontal
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      disc(44),
                      const SizedBox(width: 16),
                      Expanded(child: label),
                    ],
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      disc(52),
                      const SizedBox(height: 4),
                      label,
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// The bin on a category that a tap would delete.
class _DeleteBadge extends StatelessWidget {
  const _DeleteBadge();

  @override
  Widget build(BuildContext context) {
    final surface = WallyTheme.brandOf(context).raisedSurface;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: WallyTheme.semanticOf(context).negative,
        shape: BoxShape.circle,
        border: Border.all(color: surface, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Icon(Icons.close, size: 14, color: surface),
      ),
    );
  }
}
