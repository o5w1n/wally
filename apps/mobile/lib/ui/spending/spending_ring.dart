import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../theme/wally_theme.dart';

/// One slice of [SpendingRing], ready to draw.
@immutable
class RingSlice {
  const RingSlice({
    required this.id,
    required this.name,
    required this.color,
    required this.amountPesewas,
    required this.percentLabel,
    this.named = false,
    this.thin = false,
  });

  final String id;
  final String name;
  final Color color;
  final int amountPesewas;
  final String percentLabel;

  /// Prints the name beside the percentage: for a slice the list below
  /// doesn't show in its colour.
  final bool named;

  /// Drawn at half the thickness, so colour isn't the only difference.
  final bool thin;
}

/// Where the money went, as a ring of rounded slices with their percentages
/// outside and [centre] in the middle. A picked slice lifts and says its name
/// and amount (CHR-2).
class SpendingRing extends StatefulWidget {
  const SpendingRing({
    super.key,
    required this.slices,
    required this.selectedId,
    required this.blurred,
    required this.animationKey,
    required this.semanticsLabel,
    required this.centre,
    required this.onSelect,
    required this.onClear,
  });

  final List<RingSlice> slices;
  final String? selectedId;
  final bool blurred;

  /// The ring draws itself in again when this changes.
  final Object animationKey;
  final String semanticsLabel;
  final Widget centre;
  final ValueChanged<String> onSelect;
  final VoidCallback onClear;

  @override
  State<SpendingRing> createState() => _SpendingRingState();
}

class _SpendingRingState extends State<SpendingRing>
    with TickerProviderStateMixin {
  late final AnimationController _drawn = AnimationController(
    vsync: this,
    duration: WallyMotion.count,
  );
  late final AnimationController _lift = AnimationController(
    vsync: this,
    duration: WallyMotion.standard,
    value: 1,
  );
  bool _started = false;

  void _play(AnimationController controller) {
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.value = 1;
    } else {
      controller.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _play(_drawn);
  }

  @override
  void didUpdateWidget(covariant SpendingRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animationKey != widget.animationKey) _play(_drawn);
    if (oldWidget.selectedId != widget.selectedId) _play(_lift);
  }

  @override
  void dispose() {
    _drawn.dispose();
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final labelStyle = (theme.textTheme.titleSmall ?? const TextStyle())
        .copyWith(
          color: theme.colorScheme.onSurface,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
    // Room above and below for a line of text, set at a slant to the ring.
    final margin = scaler.scale(14) * 1.8 + 12;

    return LayoutBuilder(
      builder: (context, constraints) {
        final outer = (constraints.maxWidth / 2 - 48).clamp(72.0, 114.0);
        final size = Size(constraints.maxWidth, (outer + margin) * 2);
        final geometry = _RingGeometry(
          slices: widget.slices,
          centre: size.center(Offset.zero),
          outer: outer,
        );
        // As wide as the hole a line or two from its middle.
        final hole = geometry.inner * 1.7;

        return Semantics(
          key: const ValueKey('spending_ring'),
          container: true,
          label: widget.semanticsLabel,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (details) {
              final slice = geometry.sliceAt(details.localPosition);
              slice == null ? widget.onClear() : widget.onSelect(slice.id);
            },
            child: SizedBox.fromSize(
              size: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.square(
                    dimension: hole,
                    child: Center(child: widget.centre),
                  ),
                  AnimatedBuilder(
                    animation: Listenable.merge([_drawn, _lift]),
                    builder: (context, _) => CustomPaint(
                      size: size,
                      painter: _RingPainter(
                        geometry: geometry,
                        selectedId: widget.selectedId,
                        blurred: widget.blurred,
                        drawn: WallyMotion.easeOut.transform(_drawn.value),
                        lift: WallyMotion.lift.transform(_lift.value),
                        pageColor: brand.page,
                        labelStyle: labelStyle,
                        tagFill: theme.colorScheme.inverseSurface,
                        tagInk: theme.colorScheme.onInverseSurface,
                        scaler: scaler,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingGeometry {
  _RingGeometry({
    required this.slices,
    required this.centre,
    required this.outer,
  }) {
    final total = slices.fold<int>(0, (sum, s) => sum + s.amountPesewas);
    var angle = -math.pi / 2;
    for (final slice in slices) {
      // Exact pesewas until this last step.
      final sweep = 2 * math.pi * (slice.amountPesewas / total);
      angles.add((start: angle, sweep: sweep));
      angle += sweep;
    }
  }

  final List<RingSlice> slices;
  final Offset centre;
  final double outer;
  final List<({double start, double sweep})> angles = [];

  static const double _thickness = 26;
  static const double _halfGap = 1.5;
  static const double _corner = 5;

  double get inner => outer - _thickness;
  double get middle => (outer + inner) / 2;

  Offset at(double radius, double angle) =>
      centre + Offset(math.cos(angle), math.sin(angle)) * radius;

  RingSlice? sliceAt(Offset position) {
    final delta = position - centre;
    if (delta.distance < inner - 8 || delta.distance > outer + 16) return null;
    var angle = math.atan2(delta.dy, delta.dx);
    if (angle < -math.pi / 2) angle += 2 * math.pi;
    for (final (i, a) in angles.indexed) {
      if (angle < a.start + a.sweep) return slices[i];
    }
    return slices.last;
  }

  /// A slice with rounded corners and even gaps either side of it.
  Path pathOf(int index) {
    final (:start, :sweep) = angles[index];
    final inset = slices[index].thin ? _thickness / 4 : 0.0;
    final rOut = outer - inset;
    final rIn = inner + inset;
    final outerRect = Rect.fromCircle(center: centre, radius: rOut);
    final innerRect = Rect.fromCircle(center: centre, radius: rIn);
    if (slices.length == 1) {
      return Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(outerRect)
        ..addOval(innerRect);
    }

    var corner = _corner;
    double turn(double radius) => math.asin((corner + _halfGap) / radius);
    while (corner >= 0.5 && 2 * turn(rIn + corner) >= sweep) {
      corner -= 0.5;
    }
    final end = start + sweep;
    if (corner < 0.5) {
      // Too narrow for corners: a sliver, never nothing.
      final half = math.max(0.75, sweep * middle / 2 - _halfGap) / middle;
      final mid = start + sweep / 2;
      return Path()
        ..arcTo(outerRect, mid - half, half * 2, true)
        ..arcTo(innerRect, mid + half, -half * 2, false)
        ..close();
    }

    final radius = Radius.circular(corner);
    final outerTurn = turn(rOut - corner);
    final innerTurn = turn(rIn + corner);
    Offset side(double edge, double along, double inward) =>
        at(along, edge) +
        Offset(-math.sin(edge), math.cos(edge)) * (_halfGap * inward);
    final alongOut = (rOut - corner) * math.cos(outerTurn);
    final alongIn = (rIn + corner) * math.cos(innerTurn);
    final first = side(start, alongOut, 1);

    return Path()
      ..moveTo(first.dx, first.dy)
      ..arcToPoint(at(rOut, start + outerTurn), radius: radius)
      ..arcTo(outerRect, start + outerTurn, sweep - 2 * outerTurn, false)
      ..arcToPoint(side(end, alongOut, -1), radius: radius)
      ..lineTo(side(end, alongIn, -1).dx, side(end, alongIn, -1).dy)
      ..arcToPoint(at(rIn, end - innerTurn), radius: radius)
      ..arcTo(innerRect, end - innerTurn, -(sweep - 2 * innerTurn), false)
      ..arcToPoint(side(start, alongIn, 1), radius: radius)
      ..close();
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.geometry,
    required this.selectedId,
    required this.blurred,
    required this.drawn,
    required this.lift,
    required this.pageColor,
    required this.labelStyle,
    required this.tagFill,
    required this.tagInk,
    required this.scaler,
  });

  final _RingGeometry geometry;
  final String? selectedId;
  final bool blurred;
  final double drawn;
  final double lift;
  final Color pageColor;
  final TextStyle labelStyle;
  final Color tagFill;
  final Color tagInk;
  final TextScaler scaler;

  static const double _liftDp = 6;

  TextPainter _text(String text, {Color? color, double shrink = 1}) =>
      TextPainter(
        text: TextSpan(
          text: text,
          style: labelStyle.copyWith(
            color: color,
            fontSize: (labelStyle.fontSize ?? 14) * shrink,
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (drawn <= 0) return;
    final slices = geometry.slices;
    final selected = slices.indexWhere((s) => s.id == selectedId);

    canvas.save();
    if (drawn < 1) {
      canvas.clipPath(
        Path()
          ..moveTo(geometry.centre.dx, geometry.centre.dy)
          ..arcTo(
            Rect.fromCircle(center: geometry.centre, radius: size.longestSide),
            -math.pi / 2,
            math.min(2 * math.pi * drawn, 2 * math.pi - 0.001),
            false,
          )
          ..close(),
      );
    }
    for (var i = 0; i < slices.length; i++) {
      if (i != selected) _paintSlice(canvas, i, dimmed: selected >= 0);
    }
    if (selected >= 0) _paintSlice(canvas, selected, lifted: true);
    canvas.restore();

    if (drawn < 1) return;
    final tag = selected < 0 ? null : _paintTag(canvas, size, selected);
    _paintLabels(canvas, size, skip: selected, avoid: tag);
  }

  void _paintSlice(
    Canvas canvas,
    int index, {
    bool dimmed = false,
    bool lifted = false,
  }) {
    final color = geometry.slices[index].color;
    final (:start, :sweep) = geometry.angles[index];
    final mid = start + sweep / 2;
    final path = lifted && geometry.slices.length > 1
        ? geometry
              .pathOf(index)
              .shift(Offset(math.cos(mid), math.sin(mid)) * (_liftDp * lift))
        : geometry.pathOf(index);
    if (lifted) canvas.drawShadow(path, const Color(0xFF06362D), 4, false);
    canvas.drawPath(
      path,
      Paint()
        ..color = dimmed
            ? Color.lerp(color, pageColor, 0.45 * lift.clamp(0.0, 1.0))!
            : color,
    );
    // Faint diagonal stripes, the texture of the ring.
    canvas
      ..save()
      ..clipPath(path);
    final bounds = path.getBounds();
    final stripe = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.12)
      ..strokeWidth = 3.5;
    final step = 7 * math.sqrt2;
    final from = ((bounds.left - bounds.bottom) / step).floor() * step;
    for (var c = from; c < bounds.right - bounds.top; c += step) {
      canvas.drawLine(
        Offset(c + bounds.top, bounds.top),
        Offset(c + bounds.bottom, bounds.bottom),
        stripe,
      );
    }
    canvas.restore();
  }

  /// The picked slice's name and figures, on a dark tag beside it and clear
  /// of the total in the middle.
  Rect _paintTag(Canvas canvas, Size size, int index) {
    final slice = geometry.slices[index];
    final words = blurred
        ? '${slice.name} ${slice.percentLabel}'
        : '${slice.name} ${slice.percentLabel}, '
              '${Money.formatGhs(slice.amountPesewas)}';
    var text = _text(words, color: tagInk);
    final room = size.width - 24;
    if (text.width > room) {
      final shrink = room / text.width * 0.99;
      text.dispose();
      text = _text(words, color: tagInk, shrink: shrink);
    }
    final (:start, :sweep) = geometry.angles[index];
    final point = geometry.at(geometry.middle + _liftDp, start + sweep / 2);
    final width = text.width + 24;
    final height = text.height + 12;
    final hole = geometry.inner * 0.66;
    final below = point.dy > geometry.centre.dy;
    final top = below
        ? math.max(point.dy + 12, geometry.centre.dy + hole)
        : math.min(point.dy - 12, geometry.centre.dy - hole) - height;
    final rect = Rect.fromLTWH(
      (point.dx - width / 2).clamp(0.0, size.width - width),
      top.clamp(0.0, size.height - height),
      width,
      height,
    );
    canvas
      ..drawCircle(point, 6, Paint()..color = pageColor)
      ..drawCircle(point, 4, Paint()..color = slice.color)
      ..drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        Paint()..color = tagFill,
      );
    text
      ..paint(canvas, rect.topLeft + const Offset(12, 6))
      ..dispose();
    return rect;
  }

  /// Percentages around the ring: a named slice first, then the largest. One
  /// that would touch another, the tag or the edge is left out, because the
  /// list below prints it.
  void _paintLabels(
    Canvas canvas,
    Size size, {
    required int skip,
    required Rect? avoid,
  }) {
    final taken = [?avoid];
    final slices = geometry.slices;
    final order =
        [
          for (var i = 0; i < slices.length; i++)
            if (i != skip) i,
        ]..sort((a, b) {
          // A name goes first: nothing else on the page explains that slice.
          if (slices[a].named != slices[b].named) {
            return slices[a].named ? -1 : 1;
          }
          return slices[b].amountPesewas.compareTo(slices[a].amountPesewas);
        });
    for (final i in order) {
      final slice = slices[i];
      final (:start, :sweep) = geometry.angles[i];
      final mid = start + sweep / 2;
      for (final words in [
        if (slice.named) '${slice.name} ${slice.percentLabel}',
        slice.percentLabel,
      ]) {
        final text = _text(words);
        final reach =
            geometry.outer +
            8 +
            math.cos(mid).abs() * text.width / 2 +
            math.sin(mid).abs() * text.height / 2;
        final rect = Rect.fromCenter(
          center: geometry.at(reach, mid),
          width: text.width,
          height: text.height,
        );
        final fits =
            (Offset.zero & size).contains(rect.topLeft) &&
            (Offset.zero & size).contains(rect.bottomRight) &&
            !taken.any((other) => other.overlaps(rect.inflate(2)));
        if (fits) {
          text.paint(canvas, rect.topLeft);
          taken.add(rect);
        }
        text.dispose();
        if (fits) break;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.geometry.slices != geometry.slices ||
      old.geometry.outer != geometry.outer ||
      old.geometry.centre != geometry.centre ||
      old.selectedId != selectedId ||
      old.blurred != blurred ||
      old.drawn != drawn ||
      old.lift != lift ||
      old.pageColor != pageColor ||
      old.labelStyle != labelStyle ||
      old.scaler != scaler;
}
