import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../data/db/wally_database.dart';
import '../shared/transaction_row.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';

/// The first-scan payoff: the newest transactions as a deck seen edge-on, one
/// large card in front and the rest fanned out above and below it.
///
/// After it lands, the deck turns like a rolodex: the next card comes to the
/// front and the front card moves back, round and round. Every card keeps one
/// layout (name on the top edge, amount and date on the bottom edge), so it
/// only grows into the front card; nothing cross-fades. Each card behind is a
/// light print of its category colour, so the colours mean what they mean
/// elsewhere.
///
/// It keeps turning for as long as the screen is open. The hold between turns
/// is a timer, not a running animation, so nothing draws while the deck rests
/// (and widget tests can settle between turns). Under reduced motion it starts
/// settled and does not turn.
class ScanCardStack extends StatefulWidget {
  const ScanCardStack({super.key, required this.items});

  /// The most cards the deck shows: the front card and two on each side.
  static const int maxCards = 5;

  /// Newest first. Only the first [maxCards] are shown.
  final List<TransactionWithCategory> items;

  @override
  State<ScanCardStack> createState() => _ScanCardStackState();
}

class _ScanCardStackState extends State<ScanCardStack>
    with TickerProviderStateMixin {
  static const double _strip = 34;
  static const double _narrowPerDepth = 0.07;
  static const double _drop = 48;

  /// How long the deck rests on a card, and how long the next takes to come
  /// forward.
  static const Duration _hold = Duration(milliseconds: 1800);
  static const Duration _turn = Duration(milliseconds: 600);

  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _cycle = AnimationController(
    vsync: this,
    duration: _turn,
  );
  Timer? _holdTimer;
  int _step = 0;
  bool _started = false;

  List<TransactionWithCategory> get _shown =>
      widget.items.take(ScanCardStack.maxCards).toList();

  @override
  void initState() {
    super.initState();
    _entrance.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      HapticFeedback.lightImpact();
      _scheduleTurn();
    });
    _cycle.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      setState(() {
        _step = (_step + 1) % _shown.length;
        _cycle.value = 0;
      });
      _scheduleTurn();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void didUpdateWidget(covariant ScanCardStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    final n = _shown.length;
    if (_step >= n) _step = 0;
    // The scan's stream can grow the deck after it landed; start turning once
    // there are two cards to turn between.
    final wasTurnable =
        oldWidget.items.take(ScanCardStack.maxCards).length >= 2;
    if (!wasTurnable &&
        n >= 2 &&
        _entrance.isCompleted &&
        !_cycle.isAnimating &&
        (_holdTimer?.isActive != true)) {
      _scheduleTurn();
    }
  }

  void _scheduleTurn() {
    if (!mounted) return;
    if (_shown.length < 2 || MediaQuery.disableAnimationsOf(context)) return;
    _holdTimer?.cancel();
    _holdTimer = Timer(_hold, () {
      if (mounted) _cycle.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _entrance.dispose();
    _cycle.dispose();
    super.dispose();
  }

  double get _phase => _step + Curves.easeInOutCubic.transform(_cycle.value);

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown.isEmpty) return const SizedBox.shrink();

    final n = shown.length;
    // Slots run from `top` cards above the front to `bottom` below it.
    final top = n ~/ 2;
    final bottom = -(n - 1 - top);

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          final height = (width * 0.5).clamp(156.0, 200.0);
          final frontTop = top * _strip;

          return SizedBox(
            height: height + (top - bottom) * _strip,
            child: AnimatedBuilder(
              animation: Listenable.merge([_entrance, _cycle]),
              builder: (context, _) {
                final spread = WallyMotion.easeOut.transform(
                  ((_entrance.value - 0.35) / 0.65).clamp(0.0, 1.0),
                );
                final drop = WallyMotion.easeOut.transform(
                  (_entrance.value / 0.45).clamp(0.0, 1.0),
                );
                final phase = _phase;

                final placed = <({double s, double opacity, int i})>[
                  for (var i = 0; i < n; i++)
                    (
                      s: _slotOf(i, phase, n, top).s,
                      opacity: _slotOf(i, phase, n, top).opacity,
                      i: i,
                    ),
                ];
                // Deepest first so nearer cards cover them. Mid-turn the
                // incoming card (above) and the outgoing one (below) are
                // equally deep; the incoming one goes on top.
                placed.sort((a, b) {
                  final byDepth = b.s.abs().compareTo(a.s.abs());
                  return byDepth != 0 ? byDepth : a.s.compareTo(b.s);
                });

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final p in placed)
                      _positioned(
                        item: shown[p.i],
                        s: p.s,
                        opacity: p.opacity,
                        spread: spread,
                        // Only the newest card drops in; the rest slide out
                        // from behind it.
                        drop: p.i == 0 ? drop : 1,
                        width: width,
                        height: height,
                        frontTop: frontTop,
                      ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  /// Where card [i] sits at [phase]: its signed slot (0 front, positive above,
  /// negative below) and its opacity. A card leaving one end of the deck fades
  /// out beyond it and fades back in beyond the other end.
  ({double s, double opacity}) _slotOf(int i, double phase, int n, int top) {
    final r = ((i - phase) % n + n) % n;
    if (r <= top) return (s: r, opacity: 1);
    if (r >= top + 1) return (s: r - n, opacity: 1);
    final mid = top + 0.5;
    final opacity = ((r - mid).abs() * 2).clamp(0.0, 1.0);
    return (s: r < mid ? r : r - n, opacity: opacity);
  }

  Widget _positioned({
    required TransactionWithCategory item,
    required double s,
    required double opacity,
    required double spread,
    required double drop,
    required double width,
    required double height,
    required double frontTop,
  }) {
    final depth = s.abs();
    final cardWidth = width * (1 - depth * _narrowPerDepth);
    final front = (1 - depth).clamp(0.0, 1.0);
    return Positioned(
      left: (width - cardWidth) / 2,
      top: frontTop - s * _strip * spread - _drop * (1 - drop),
      width: cardWidth,
      height: height,
      child: Opacity(
        opacity: opacity * drop,
        child: _DeckCard(item: item, front: front),
      ),
    );
  }
}

TextStyle _cardText(double size, FontWeight weight, Color color) => TextStyle(
  fontFamily: 'Montserrat',
  fontSize: size,
  fontWeight: weight,
  color: color,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// One card of the deck. [front] runs from 0 (a card behind, where only an
/// edge shows) to 1 (the front card); the card grows into its front form.
class _DeckCard extends StatelessWidget {
  const _DeckCard({required this.item, required this.front});

  final TransactionWithCategory item;
  final double front;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final txn = item.transaction;
    final category = CategoryColors.resolveFill(
      item.category.colorHex,
      Brightness.light,
    );
    // Behind, a light print of the category colour: readable with charcoal
    // text and never lost against the Deep Green page. In front, paper.
    final print = Color.alphaBlend(
      category.withValues(alpha: 0.4),
      brand.paper,
    );
    final fill = Color.lerp(print, brand.paper, front)!;
    final glyph =
        ThemeData.estimateBrightnessForColor(category) == Brightness.dark
        ? brand.paper
        : brand.charcoal;
    final ink = brand.charcoal;
    final muted = ink.withValues(alpha: 0.68);
    final disc = lerpDouble(24, 40, front)!;
    final edge = lerpDouble(_ScanCardStackState._strip, 72, front)!;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(lerpDouble(20, 24, front)!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: lerpDouble(16, 24, front)!),
        child: Column(
          children: [
            SizedBox(
              height: edge,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      transactionTitle(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _cardText(
                        lerpDouble(14, 16, front)!,
                        FontWeight.w500,
                        ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: disc,
                    height: disc,
                    decoration: BoxDecoration(
                      color: category,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      categoryIconData(item.category.icon),
                      size: disc / 2,
                      color: glyph,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            SizedBox(
              height: edge,
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: WallyMoneyText(
                        txn.amountPesewas,
                        showSign: txn.direction == Direction.inflow,
                        style: _cardText(
                          lerpDouble(16, 36, front)!,
                          FontWeight.w600,
                          ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AccraTime.formatDayHeader(txn.occurredAt),
                    style: _cardText(
                      lerpDouble(12, 14, front)!,
                      FontWeight.w500,
                      muted,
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
