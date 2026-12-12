import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../theme/wally_theme.dart';

/// Text scale at which the amount moves under the title instead of beside it
/// (A11Y-5): from here a long amount no longer fits beside a readable title.
const double _stackedTextScale = 1.5;

/// One ledger row for Today and Activity.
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
    this.showFee = false,
    this.trailingHint,
  });

  final TransactionWithCategory item;
  final bool blur;
  final DateTime nowUtc;
  final VoidCallback onTap;
  final bool showFee;
  final String? trailingHint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final txn = item.transaction;
    final cat = item.category;
    final isInflow = txn.direction == Direction.inflow;
    final feeTotal = showFee ? txn.feePesewas + txn.taxPesewas : 0;
    final catColor = parseHexColor(cat.colorHex);
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;
    final when = AccraTime.formatRelativeDateTime(
      txn.occurredAt,
      nowUtc: nowUtc,
    );

    final amount = WallyMoneyText(
      isInflow ? txn.amountPesewas : -txn.amountPesewas,
      blurred: blur,
      showSign: true,
      style: theme.textTheme.bodyLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: isInflow ? semantic.positive : theme.colorScheme.onSurface,
      ),
    );
    final fee = feeTotal > 0
        ? Text(
            blur ? 'Fee ••••' : 'Fee ${Money.formatGhs(feeTotal)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: semantic.warning,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          )
        : null;

    return Semantics(
      container: true,
      button: true,
      label: transactionSemanticsLabel(
        item,
        blur: blur,
        nowUtc: nowUtc,
        showFee: showFee,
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
                CircleAvatar(
                  backgroundColor: catColor.withValues(alpha: 0.14),
                  child: Icon(categoryIconData(cat.icon), color: catColor),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _title(item),
                        maxLines: stacked ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${cat.name} · $when'
                        '${trailingHint != null ? ' · $trailingHint' : ''}',
                        maxLines: stacked ? null : 1,
                        overflow: stacked ? null : TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                        ),
                      ),
                      if (stacked) ...[const SizedBox(height: 4), amount, ?fee],
                    ],
                  ),
                ),
                if (!stacked) ...[
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [amount, ?fee],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _title(TransactionWithCategory item) {
  final txn = item.transaction;
  for (final candidate in [txn.counterpartyName, txn.note, txn.reference]) {
    if (candidate != null && candidate.trim().isNotEmpty) return candidate;
  }
  return item.category.name;
}

/// The single phrase a screen reader speaks for a ledger row (A11Y-7).
String transactionSemanticsLabel(
  TransactionWithCategory item, {
  required bool blur,
  required DateTime nowUtc,
  bool showFee = false,
  String? hint,
}) {
  final txn = item.transaction;
  final name = txn.counterpartyName?.trim();
  final hasName = name != null && name.isNotEmpty;
  final String lead;
  if (txn.direction == Direction.inflow) {
    lead = hasName ? 'Received from $name' : 'Received: ${_title(item)}';
  } else if (!hasName) {
    lead = 'Spent: ${_title(item)}';
  } else {
    lead = switch (txn.type) {
      TransactionType.billPayment ||
      TransactionType.airtimeData => 'Paid $name',
      TransactionType.cashOut => 'Cash out at $name',
      _ => 'Sent to $name',
    };
  }

  final feeTotal = txn.feePesewas + txn.taxPesewas;
  return [
    lead,
    blur ? 'amount hidden' : spokenCedis(txn.amountPesewas),
    if (showFee && feeTotal > 0 && !blur) 'fee ${spokenCedis(feeTotal)}',
    item.category.name,
    AccraTime.formatRelativeDateTime(txn.occurredAt, nowUtc: nowUtc),
    ?hint,
  ].join(', ');
}

/// Integer pesewas as a screen reader should say them: "1,250 cedis 50 pesewas".
String spokenCedis(int pesewas) {
  final abs = pesewas.abs();
  final cedis = abs ~/ 100;
  final rest = abs % 100;
  final cediText = Money.formatGhs(
    cedis * 100,
    trimZeroDecimals: true,
  ).replaceFirst('GH₵', '');
  final parts = [
    if (cedis > 0 || rest == 0) '$cediText ${cedis == 1 ? 'cedi' : 'cedis'}',
    if (rest > 0) '$rest ${rest == 1 ? 'pesewa' : 'pesewas'}',
  ];
  return '${pesewas < 0 ? 'minus ' : ''}${parts.join(' ')}';
}
