import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../core/display_name.dart';
import '../../data/db/wally_database.dart';
import '../theme/wally_theme.dart';

/// The colour of the card at [position] in a run: white, butter, blush, then
/// white again, so each card shows its colour behind before it comes forward.
Color _cardColor(WallyBrandPalette brand, int position) =>
    switch (position % 3) {
      0 => brand.raisedSurface,
      1 => brand.butter,
      _ => brand.blush,
    };

/// The payment being sorted: who, what they typed in MoMo, how much and when
/// (VIS-4).
class SortPaymentCard extends StatelessWidget {
  const SortPaymentCard({
    super.key,
    required this.txn,
    required this.nowUtc,
    required this.blur,
    this.position = 0,
    this.flying = false,
  });

  final Transaction txn;
  final DateTime nowUtc;
  final bool blur;

  /// Its place in the run, from 0, which sets its colour.
  final int position;

  /// The copy on its way to a category. It casts a shadow, to stand out from
  /// the page, and isn't the summary.
  final bool flying;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Butter and blush are pale in dark mode too, so they need dark text.
    final pale = position % 3 != 0 && theme.brightness == Brightness.dark;
    return Theme(
      data: pale ? WallyTheme.light() : theme,
      child: Builder(builder: _card),
    );
  }

  Widget _card(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final name = txn.counterpartyName?.trim() ?? '';
    final reference = txn.reference?.trim() ?? '';
    final title = name.isNotEmpty
        ? displayName(name)
        : reference.isNotEmpty
        ? reference
        : 'MoMo send';
    final isInflow = txn.direction == Direction.inflow;

    return Container(
      // Room for a one-line reference whether or not there is one, so cards
      // are the same height and the grid below stays put.
      constraints: BoxConstraints(
        minHeight: 32 + MediaQuery.textScalerOf(context).scale(136),
      ),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor(WallyTheme.brandOf(context), position),
        borderRadius: BorderRadius.circular(24),
        boxShadow: flying
            ? const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: MergeSemantics(
        child: Column(
          key: flying ? null : const ValueKey('sort_summary'),
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleLarge),
                // What the user typed in MoMo is often the answer.
                if (reference.isNotEmpty && reference != title)
                  Text(
                    '“$reference”',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge,
                  ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: WallyMoneyText(
                    txn.amountPesewas,
                    showSign: isInflow,
                    smallPesewas: true,
                    blurred: blur,
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: isInflow ? semantic.positive : null,
                    ),
                  ),
                ),
                Text(
                  AccraTime.formatRelativeDateTime(
                    txn.occurredAt,
                    nowUtc: nowUtc,
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: semantic.mutedText,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// [child] lying slightly askew on the cards still to come.
class SortCardPile extends StatelessWidget {
  const SortCardPile({
    super.key,
    required this.behind,
    required this.position,
    required this.child,
  });

  final int behind;

  /// Of the card in front, from 0.
  final int position;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    Widget card(Color color, {required double angle, required double lift}) =>
        Positioned.fill(
          child: Transform.translate(
            offset: Offset(0, -lift),
            child: Transform.rotate(
              angle: angle,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (behind > 1)
            card(_cardColor(brand, position + 2), angle: -0.045, lift: 8),
          if (behind > 0)
            card(_cardColor(brand, position + 1), angle: 0.035, lift: 6),
          SizedBox(
            width: double.infinity,
            child: Transform.rotate(angle: -0.012, child: child),
          ),
        ],
      ),
    );
  }
}
