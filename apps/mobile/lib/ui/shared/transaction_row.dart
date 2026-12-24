import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../core/display_name.dart';
import '../../data/db/default_categories.dart';
import '../../data/db/wally_database.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';

export '../../core/display_name.dart';

/// Text scale at which the amount moves under the title instead of beside it
/// (A11Y-5): from here a long amount no longer fits beside a readable title.
/// Just under Android's 1.3 step, which can arrive as 1.2999.
const double _stackedTextScale = 1.25;

/// One ledger row for Today and Activity.
///
/// Expenses show the plain amount; money in keeps `+` and the positive colour
/// (A11Y-6). Fees live in the detail sheet and the Activity summary, not on
/// the row.
///
/// TalkBack reads it as a single phrase (A11Y-7), e.g. "Sent to Ama Mensah,
/// 45 cedis, Food & Market, today at 2:14 PM".
class TransactionRow extends StatelessWidget {
  const TransactionRow({
    super.key,
    required this.item,
    required this.blur,
    required this.nowUtc,
    required this.onTap,
    this.trailingHint,
    this.compactSubtitle = false,
    this.underDayHeader = false,
    this.showCategory = true,
  });

  final TransactionWithCategory item;
  final bool blur;
  final DateTime nowUtc;
  final VoidCallback onTap;
  final String? trailingHint;
  final bool compactSubtitle;

  /// The row sits under a day header, so its meta drops the time and shows
  /// the category alone. The detail sheet and TalkBack label keep the time.
  final bool underDayHeader;

  /// False where every row shares one category and action (the To sort
  /// queue): the meta line then shows the MoMo reference, if there is one,
  /// and the time. TalkBack still hears the hint.
  final bool showCategory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final txn = item.transaction;
    final cat = item.category;
    final isInflow = txn.direction == Direction.inflow;
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;
    final when = AccraTime.formatRelativeDateTime(
      txn.occurredAt,
      nowUtc: nowUtc,
    );
    final title = transactionTitle(item);
    final hint = trailingHint != null ? ' · $trailingHint' : '';
    final unsorted = cat.id == DefaultCategoryIds.notSortedYet;
    final categoryLabel = unsorted ? 'What was it for?' : cat.name;
    final reference = showCategory ? null : _referenceBesideTitle(txn, title);
    final subtitle = !showCategory
        ? [?reference, when].join(' · ')
        : underDayHeader
        ? '$categoryLabel$hint'
        : compactSubtitle
        ? '${title == cat.name ? when : categoryLabel}$hint'
        : '$categoryLabel · $when$hint';

    final amount = WallyMoneyText(
      txn.amountPesewas,
      blurred: blur,
      showSign: isInflow,
      style: theme.textTheme.bodyLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: isInflow ? semantic.positive : theme.colorScheme.onSurface,
      ),
    );

    return Semantics(
      container: true,
      button: true,
      label: transactionSemanticsLabel(
        item,
        blur: blur,
        nowUtc: nowUtc,
        reference: reference,
        hint: trailingHint,
      ),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                if (unsorted)
                  UnsortedDisc(name: txn.counterpartyName)
                else
                  CategoryDisc(category: cat),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: stacked ? null : 1,
                        overflow: stacked ? null : TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                        ),
                      ),
                      // A figure never breaks across lines; at the largest
                      // sizes it shrinks to the row's width instead.
                      if (stacked) ...[
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: amount,
                        ),
                      ],
                    ],
                  ),
                ),
                if (!stacked) ...[const SizedBox(width: 12), amount],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Who a payment went to, in a dashed ring, until it's sorted. Sorting fills
/// the disc with the category's colour, so the list brightens as it's done.
class UnsortedDisc extends StatelessWidget {
  const UnsortedDisc({super.key, required this.name, this.size = 40});

  /// The name as MoMo sent it. Without a usable one the ring holds a `?`.
  final String? name;
  final double size;

  static String? initialsOf(String? name) {
    final words = displayName(name ?? '')
        .split(RegExp(r'[^\p{L}]+', unicode: true))
        .where((word) => word.isNotEmpty)
        .take(2);
    if (words.isEmpty) return null;
    return words.map((word) => word.characters.first.toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final ink = WallyTheme.brandOf(context).accent;
    final initials = initialsOf(name);
    return CustomPaint(
      painter: _DashedRingPainter(ink),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: initials == null
              ? Icon(Icons.question_mark, size: size * 0.45, color: ink)
              : Text(
                  initials,
                  // The ring keeps its size, so its letters do too.
                  textScaler: TextScaler.noScaling,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: ink),
                ),
        ),
      ),
    );
  }
}

class _DashedRingPainter extends CustomPainter {
  const _DashedRingPainter(this.color);

  final Color color;

  static const int _dashes = 20;
  static const double _strokeWidth = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth;
    final ring = (Offset.zero & size).deflate(_strokeWidth / 2);
    const step = 2 * math.pi / _dashes;
    for (var i = 0; i < _dashes; i++) {
      canvas.drawArc(ring, i * step, step * 0.6, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRingPainter old) => old.color != color;
}

/// A category as a solid disc: its colour as the fill, the glyph in paper or
/// charcoal, whichever contrasts more (every seed colour reaches 4:1).
class CategoryDisc extends StatelessWidget {
  const CategoryDisc({
    super.key,
    required this.category,
    this.size = 40,
    this.fill,
  });

  final Category category;
  final double size;

  /// Replaces the category's own colour.
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fill =
        this.fill ??
        CategoryColors.resolveFill(category.colorHex, theme.brightness);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: Icon(
        categoryIconData(category.icon),
        size: size * 0.5,
        color: discGlyphColor(fill),
      ),
    );
  }
}

/// Paper or charcoal, whichever reads better on [fill].
Color discGlyphColor(Color fill) {
  final paper = WallyBrandPalette.light.paper;
  final charcoal = WallyBrandPalette.light.charcoal;
  double ratio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
  }

  return ratio(fill, paper) >= ratio(fill, charcoal) ? paper : charcoal;
}

/// The name a ledger row shows: counterparty, then note, then reference,
/// then the category name. SMS names arrive in capitals and are shown in
/// title case; what the user typed is shown as typed.
String transactionTitle(TransactionWithCategory item) {
  final txn = item.transaction;
  final name = txn.counterpartyName;
  if (name != null && name.trim().isNotEmpty) return displayName(name);
  for (final candidate in [txn.note, txn.reference]) {
    if (candidate != null && candidate.trim().isNotEmpty) return candidate;
  }
  return item.category.name;
}

/// What the user typed in MoMo for [txn], unless the [title] already says it.
String? _referenceBesideTitle(Transaction txn, String title) {
  final reference = txn.reference?.trim();
  if (reference == null || reference.isEmpty || reference == title.trim()) {
    return null;
  }
  return reference;
}

/// The single phrase a screen reader speaks for a ledger row (A11Y-7).
String transactionSemanticsLabel(
  TransactionWithCategory item, {
  required bool blur,
  required DateTime nowUtc,
  String? reference,
  String? hint,
}) {
  final txn = item.transaction;
  final raw = txn.counterpartyName;
  final name = raw == null ? null : displayName(raw);
  final hasName = name != null && name.isNotEmpty;
  final String lead;
  if (txn.direction == Direction.inflow) {
    lead = !hasName
        ? 'Received: ${transactionTitle(item)}'
        : txn.type == TransactionType.cashIn
        ? 'Cash deposit at $name'
        : 'Received from $name';
  } else if (!hasName) {
    lead = 'Spent: ${transactionTitle(item)}';
  } else {
    lead = switch (txn.type) {
      TransactionType.billPayment ||
      TransactionType.airtimeData => 'Paid $name',
      TransactionType.cashOut => 'Cash out at $name',
      _ => 'Sent to $name',
    };
  }

  return [
    lead,
    blur ? 'amount hidden' : spokenCedis(txn.amountPesewas),
    item.category.name,
    if (reference != null) 'reference $reference',
    AccraTime.formatRelativeDateTime(txn.occurredAt, nowUtc: nowUtc),
    ?hint,
  ].join(', ');
}
