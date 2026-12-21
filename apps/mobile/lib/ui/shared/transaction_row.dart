import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';

/// Text scale at which the amount moves under the title instead of beside it
/// (A11Y-5): from here a long amount no longer fits beside a readable title.
const double _stackedTextScale = 1.5;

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
  /// queue): the meta line then shows only the time. TalkBack still hears
  /// the hint.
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
    final subtitle = !showCategory
        ? when
        : underDayHeader
        ? '${cat.name}$hint'
        : compactSubtitle
        ? '${title == cat.name ? when : cat.name}$hint'
        : '${cat.name} · $when$hint';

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
        hint: trailingHint,
      ),
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                CategoryDisc(category: cat),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: stacked ? 2 : 1,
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

/// A category as a solid disc: its colour as the fill, the glyph in paper or
/// charcoal, whichever contrasts more (every seed colour reaches 4:1).
class CategoryDisc extends StatelessWidget {
  const CategoryDisc({super.key, required this.category, this.size = 40});

  final Category category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fill = CategoryColors.resolveFill(
      category.colorHex,
      theme.brightness,
    );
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
  const paper = Color(0xFFFFFBF2);
  const charcoal = Color(0xFF242424);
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

/// Merchant acronyms that keep their capitals. Short given names such as
/// `AMA` or `YAW` must still be title-cased, so length alone can't decide.
const _keptAcronyms = {
  'ADB',
  'AT',
  'CBG',
  'DSTV',
  'ECG',
  'GCB',
  'GOIL',
  'GRA',
  'GTV',
  'GWCL',
  'KFC',
  'MTN',
  'NHIS',
  'NIB',
  'SIC',
  'SSNIT',
  'UBA',
  'UMB',
  'VRA',
};

/// `KOFI ADJEI MENSAH` becomes `Kofi Adjei Mensah`. Known acronyms such as
/// `MTN` or `ECG`, and vowel-less tokens, stay as they are; a name with any
/// lowercase letter is left untouched. Display only: the stored name never
/// changes.
String displayName(String raw) {
  final name = raw.trim();
  if (name != name.toUpperCase()) return name;
  return name
      .split(RegExp(r'\s+'))
      .map((word) {
        final letters = word.replaceAll(RegExp(r'[^A-Za-z]'), '');
        if (_keptAcronyms.contains(letters) ||
            !letters.contains(RegExp('[AEIOUY]'))) {
          return word;
        }
        return word.toLowerCase().replaceFirstMapped(
          RegExp('[a-z]'),
          (m) => m[0]!.toUpperCase(),
        );
      })
      .join(' ');
}

/// The single phrase a screen reader speaks for a ledger row (A11Y-7).
String transactionSemanticsLabel(
  TransactionWithCategory item, {
  required bool blur,
  required DateTime nowUtc,
  String? hint,
}) {
  final txn = item.transaction;
  final raw = txn.counterpartyName;
  final name = raw == null ? null : displayName(raw);
  final hasName = name != null && name.isNotEmpty;
  final String lead;
  if (txn.direction == Direction.inflow) {
    lead = hasName
        ? 'Received from $name'
        : 'Received: ${transactionTitle(item)}';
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
    AccraTime.formatRelativeDateTime(txn.occurredAt, nowUtc: nowUtc),
    ?hint,
  ].join(', ');
}
