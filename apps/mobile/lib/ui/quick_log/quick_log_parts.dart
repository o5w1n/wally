import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../data/db/wally_database.dart';
import '../shared/transaction_row.dart';
import '../shared/wally_segment_track.dart';
import '../theme/wally_theme.dart';
import 'amount_input_formatter.dart';

/// Expense · Income on the shared neutral track.
class QuickLogDirectionToggle extends StatelessWidget {
  const QuickLogDirectionToggle({
    super.key,
    required this.direction,
    required this.onChanged,
  });

  final Direction direction;
  final ValueChanged<Direction> onChanged;

  @override
  Widget build(BuildContext context) {
    return WallySegmentTrack<Direction>(
      segments: const [
        WallySegment(
          value: Direction.outflow,
          label: 'Expense',
          key: ValueKey('quick_log_direction_outflow'),
        ),
        WallySegment(
          value: Direction.inflow,
          label: 'Income',
          key: ValueKey('quick_log_direction_inflow'),
        ),
      ],
      selected: direction,
      onChanged: onChanged,
    );
  }
}

/// Rows grouped on the deeper page colour, so they read as one block on the
/// paper sheet.
class QuickLogRowGroup extends StatelessWidget {
  const QuickLogRowGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final rows = <Widget>[];
    for (final child in children) {
      if (rows.isNotEmpty) {
        rows.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: 60,
            endIndent: 16,
            color: brand.ink.withValues(alpha: 0.08),
          ),
        );
      }
      rows.add(child);
    }
    return Material(
      color: brand.inset,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: rows),
    );
  }
}

/// One line: a leading glyph, the text, and an optional trailing control.
class QuickLogRow extends StatelessWidget {
  const QuickLogRow({
    super.key,
    required this.leading,
    required this.label,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.muted = false,
  });

  final Widget leading;
  final String label;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final row = InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
          child: Row(
            children: [
              SizedBox(width: 32, child: Center(child: leading)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: muted ? FontWeight.w400 : FontWeight.w500,
                        color: muted ? semantic.mutedText : null,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.mutedText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
    return onTap == null ? row : MergeSemantics(child: row);
  }
}

/// The category row: tapping opens the picker.
class QuickLogCategoryRow extends StatelessWidget {
  const QuickLogCategoryRow({
    super.key,
    required this.category,
    required this.onTap,
  });

  final Category category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      hint: 'Tap to change category',
      child: QuickLogRow(
        leading: CategoryDisc(category: category, size: 32),
        label: category.name,
        onTap: onTap,
        trailing: Icon(
          Icons.chevron_right,
          size: 20,
          color: WallyTheme.semanticOf(context).mutedText,
        ),
      ),
    );
  }
}

/// The cash-on-hand switch, in one line with what's left in the pool.
class QuickLogCashRow extends StatelessWidget {
  const QuickLogCashRow({
    super.key,
    required this.value,
    required this.cashPoolRemaining,
    required this.onChanged,
  });

  final bool value;
  final int cashPoolRemaining;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final semantic = WallyTheme.semanticOf(context);
    void toggle(bool next) {
      HapticFeedback.selectionClick();
      onChanged(next);
    }

    return QuickLogRow(
      leading: Icon(
        Icons.payments_outlined,
        size: 22,
        color: semantic.mutedText,
      ),
      label: 'Paid from cash',
      subtitle: '${Money.formatGhs(cashPoolRemaining)} on hand',
      onTap: () => toggle(!value),
      trailing: Switch.adaptive(value: value, onChanged: toggle),
    );
  }
}

/// The quiet switch between typing and the full form, at the sheet's foot.
class QuickLogModeRow extends StatelessWidget {
  const QuickLogModeRow({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = WallyTheme.semanticOf(context);
    return Center(
      child: TextButton.icon(
        onPressed: onTap,
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: semantic.mutedText,
          shape: const StadiumBorder(),
        ),
        icon: Icon(icon, size: 20),
        label: Text(label),
      ),
    );
  }
}

/// The amount as the sheet's centrepiece: big, centred, no box around it.
class QuickLogAmountField extends StatelessWidget {
  const QuickLogAmountField({
    super.key,
    required this.controller,
    required this.fieldKey,
    required this.onChanged,
  });

  final TextEditingController controller;
  final Key fieldKey;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = WallyTheme.semanticOf(context).mutedText;
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.5;
    final amountStyle =
        (largeText
                ? theme.textTheme.headlineMedium
                : theme.textTheme.headlineLarge)
            ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    // Material draws a floating label at three quarters of this.
    final labelStyle = theme.textTheme.bodyLarge?.copyWith(color: muted);
    return TextField(
      key: fieldKey,
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [AmountInputFormatter()],
      textAlign: TextAlign.center,
      style: amountStyle,
      decoration: InputDecoration(
        labelText: 'Amount in GH₵',
        floatingLabelBehavior: FloatingLabelBehavior.always,
        floatingLabelAlignment: FloatingLabelAlignment.center,
        labelStyle: labelStyle,
        floatingLabelStyle: labelStyle,
        hintText: '0.00',
        hintStyle: amountStyle?.copyWith(color: muted),
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
      ),
      onChanged: (_) => onChanged(),
    );
  }
}

/// A borderless note field that sits in a [QuickLogRowGroup].
class QuickLogNoteRow extends StatelessWidget {
  const QuickLogNoteRow({
    super.key,
    required this.controller,
    required this.fieldKey,
  });

  final TextEditingController controller;
  final Key fieldKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Icon(
              Icons.notes,
              size: 22,
              color: WallyTheme.semanticOf(context).mutedText,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              key: fieldKey,
              controller: controller,
              style: Theme.of(context).textTheme.bodyLarge,
              decoration: const InputDecoration(
                labelText: 'Note',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A one-line error under the rows, in the semantic negative colour.
class QuickLogError extends StatelessWidget {
  const QuickLogError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: WallyTheme.semanticOf(context).negative,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Error copy when a cash expense is bigger than the cash on hand.
String quickLogOverCashText(int cashPoolRemaining) =>
    'More than your cash on hand (${Money.formatGhs(cashPoolRemaining)})';

/// Scrolls [children] and keeps [footer] pinned below them, so Save and the
/// reason it is off stay visible above the keyboard.
class QuickLogPinnedLayout extends StatelessWidget {
  const QuickLogPinnedLayout({
    super.key,
    required this.children,
    this.footer = const [],
  });

  final List<Widget> children;
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    Widget column(List<Widget> children) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );

    // Landscape with the keyboard up leaves no room to pin anything.
    final pinnedNeeds = 130 * MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final pinned = constraints.maxHeight >= pinnedNeeds;
        return column([
          Flexible(
            child: SingleChildScrollView(
              child: column([...children, if (!pinned) ...footer]),
            ),
          ),
          if (pinned) ...footer,
        ]);
      },
    );
  }
}
