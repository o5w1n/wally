import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// SM-4 moods, in priority order (first match wins at the call site).
enum WallyMood {
  hiding,
  peeking,
  celebrating,
  concerned,
  curious,
  sleepy,
  content,
}

/// Wally on his own: the blob character without the card stack.
///
/// The logo lockup ([WallyMascotMark]) stays for brand moments (splash,
/// onboarding). This is the companion that reacts to the user's money.
/// Silhouette and eye proportions are measured from the Onee avatar export.
///
/// Motion follows MAS-4/MAS-6: it animates only when [mood] changes or on a
/// tap, never loops, jumps to the rest pose when the app leaves the
/// foreground, and snaps straight to the static pose under reduced motion.
class WallyMascot extends StatefulWidget {
  const WallyMascot({
    super.key,
    this.mood = WallyMood.content,
    this.size = 84,
    this.semanticLabel,
    this.eyeColor,
    this.onTap,
  });

  final WallyMood mood;

  /// Width and height of the square box. The body sits in the lower part so a
  /// hop is never clipped.
  final double size;

  /// Overrides the default MAS-6 label, e.g. to include the amount or count.
  final String? semanticLabel;

  final Color? eyeColor;

  /// Called after the tap hop starts.
  final VoidCallback? onTap;

  static String defaultLabel(WallyMood mood) => switch (mood) {
    WallyMood.hiding => 'Wally covers his eyes',
    WallyMood.peeking => 'Wally peeks at you: amount hidden',
    WallyMood.celebrating => 'Wally celebrates',
    WallyMood.concerned => 'Wally looks attentive: over budget',
    WallyMood.curious => 'Wally looks curious: transactions to sort',
    WallyMood.sleepy => 'Wally looks sleepy after 18:00',
    WallyMood.content => 'Wally looks calm',
  };

  @override
  State<WallyMascot> createState() => _WallyMascotState();
}

class _WallyMascotState extends State<WallyMascot>
    with TickerProviderStateMixin {
  late final AnimationController _moodCtrl;
  late final AnimationController _hopCtrl;
  late final AppLifecycleListener _lifecycle;
  late WallyPose _from;
  late WallyMood _target;

  static const _hopDuration = Duration(milliseconds: 420);

  static Duration _durationFor(WallyMood mood) => switch (mood) {
    WallyMood.hiding => const Duration(milliseconds: 260),
    WallyMood.peeking => const Duration(milliseconds: 1100),
    WallyMood.celebrating => const Duration(milliseconds: 1100),
    WallyMood.concerned => const Duration(milliseconds: 220),
    WallyMood.curious => const Duration(milliseconds: 240),
    WallyMood.sleepy => const Duration(milliseconds: 300),
    WallyMood.content => const Duration(milliseconds: 200),
  };

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _target = widget.mood;
    _from = WallyPose.of(_target);
    _moodCtrl = AnimationController(vsync: this, value: 1);
    _hopCtrl = AnimationController(vsync: this, duration: _hopDuration);
    _lifecycle = AppLifecycleListener(
      onInactive: _settle,
      onHide: _settle,
      onPause: _settle,
    );
  }

  @override
  void didUpdateWidget(WallyMascot old) {
    super.didUpdateWidget(old);
    if (widget.mood == _target) return;
    _from = _currentPose();
    _target = widget.mood;
    _hopCtrl.value = 0;
    if (_reduceMotion) {
      _moodCtrl.value = 1;
      return;
    }
    _moodCtrl
      ..duration = _durationFor(_target)
      ..forward(from: 0);
  }

  void _settle() {
    _moodCtrl.value = 1;
    _hopCtrl.value = 0;
  }

  void _handleTap() {
    if (!_reduceMotion) _hopCtrl.forward(from: 0);
    widget.onTap?.call();
  }

  WallyPose _currentPose() {
    final to = WallyPose.of(_target);
    if (_target == WallyMood.peeking) return _peekPose(_moodCtrl.value);
    final t = _moodCtrl.value;
    final eased = _target == WallyMood.hiding
        ? Curves.easeOutBack.transform(t)
        : Curves.easeOutCubic.transform(t);
    var pose = WallyPose.lerp(_from, to, eased);
    if (_target == WallyMood.celebrating && t < 1) {
      pose = pose.withHop(_celebrateHop(t), wink: _celebrateWink(t));
    }
    return _withTapHop(pose);
  }

  WallyPose _withTapHop(WallyPose pose) {
    final h = _hopCtrl.value;
    if (h <= 0 || h >= 1) return pose;
    return pose.withHop(math.sin(math.pi * h) * 0.06);
  }

  /// Both paws go up, then one slips down and a narrowed eye looks out.
  WallyPose _peekPose(double t) {
    final covered = WallyPose.of(WallyMood.hiding);
    final pose = t < 0.55
        ? WallyPose.lerp(
            _from,
            covered,
            Curves.easeOutBack.transform((t / 0.25).clamp(0.0, 1.0)),
          )
        : WallyPose.lerp(
            covered,
            WallyPose.of(WallyMood.peeking),
            Curves.easeOutCubic.transform((t - 0.55) / 0.45),
          );
    return _withTapHop(pose);
  }

  // Two hops, the second smaller, inside the 1.1 s celebrate window.
  static double _celebrateHop(double t) {
    if (t < 0.45) return math.sin(math.pi * t / 0.45) * 0.10;
    if (t < 0.75) return math.sin(math.pi * (t - 0.45) / 0.30) * 0.04;
    return 0;
  }

  // The wink closes and reopens once, then settles on the happy eye.
  static double? _celebrateWink(double t) {
    if (t < 0.2) return t / 0.2;
    return null;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _moodCtrl.dispose();
    _hopCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final eyes = widget.eyeColor ?? _charcoal;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      image: true,
      label: widget.semanticLabel ?? WallyMascot.defaultLabel(widget.mood),
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleTap,
          child: SizedBox.square(
            dimension: widget.size,
            child: AnimatedBuilder(
              animation: Listenable.merge([_moodCtrl, _hopCtrl]),
              builder: (context, _) => CustomPaint(
                painter: _WallyPainter(
                  pose: _currentPose(),
                  eyeColor: eyes,
                  bodyColor: isDark ? _cream : _blush,
                  pawColor: isDark ? _creamPaw : _paw,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _blush = Color(0xFFFFE5E5);
const _charcoal = Color(0xFF242424);
const _paw = Color(0xFFF2B8B8);

// Dark mode's fills are bright, and pink fights the turquoise one.
const _cream = Color(0xFFFFF4E0);
const _creamPaw = Color(0xFFEBC48F);

/// Every value is a fraction of the body box (width or height), so the pose
/// reads the same at any size.
@immutable
class WallyPose {
  const WallyPose({
    this.dy = 0,
    this.tilt = 0,
    this.squashX = 1,
    this.squashY = 1,
    this.eyeDx = 0,
    this.eyeDy = 0,
    this.eyeScaleY = 1,
    this.lid = 0,
    this.wink = 0,
    this.brows = 0,
    this.paws = 0,
    this.peek = 0,
  });

  /// Body offset, fraction of body height. Negative is up.
  final double dy;

  /// Radians, clockwise.
  final double tilt;
  final double squashX;
  final double squashY;
  final double eyeDx;
  final double eyeDy;
  final double eyeScaleY;

  /// How much of each eye a body-coloured upper lid covers, 0..1.
  final double lid;

  /// Right eye as a happy closed arc, 0..1.
  final double wink;

  /// Lifted inner brows (attentive, never a frown), 0..1.
  final double brows;

  /// Paws raised over the eyes, 0..1.
  final double paws;

  /// Right paw lowered from a narrowed eye, 0..1. Needs [paws].
  final double peek;

  static WallyPose of(WallyMood mood) => switch (mood) {
    WallyMood.hiding => const WallyPose(
      dy: 0.03,
      paws: 1,
      squashY: 0.97,
      squashX: 1.02,
    ),
    WallyMood.peeking => const WallyPose(
      dy: 0.01,
      tilt: 3 * math.pi / 180,
      paws: 1,
      peek: 1,
    ),
    WallyMood.celebrating => const WallyPose(
      dy: -0.03,
      tilt: -4 * math.pi / 180,
      wink: 1,
    ),
    WallyMood.concerned => const WallyPose(
      dy: -0.01,
      eyeScaleY: 1.06,
      brows: 1,
    ),
    WallyMood.curious => const WallyPose(
      dy: -0.04,
      tilt: 4 * math.pi / 180,
      eyeDx: 0.06,
      eyeDy: 0.035,
    ),
    WallyMood.sleepy => const WallyPose(
      dy: 0.03,
      squashX: 1.03,
      squashY: 0.96,
      eyeDy: 0.03,
      eyeScaleY: 0.85,
      lid: 0.58,
    ),
    WallyMood.content => const WallyPose(),
  };

  static WallyPose lerp(WallyPose a, WallyPose b, double t) {
    double l(double x, double y) => lerpDouble(x, y, t) ?? y;
    return WallyPose(
      dy: l(a.dy, b.dy),
      tilt: l(a.tilt, b.tilt),
      squashX: l(a.squashX, b.squashX),
      squashY: l(a.squashY, b.squashY),
      eyeDx: l(a.eyeDx, b.eyeDx),
      eyeDy: l(a.eyeDy, b.eyeDy),
      eyeScaleY: l(a.eyeScaleY, b.eyeScaleY),
      lid: l(a.lid, b.lid),
      wink: l(a.wink, b.wink).clamp(0, 1),
      brows: l(a.brows, b.brows).clamp(0, 1),
      paws: l(a.paws, b.paws),
      peek: l(a.peek, b.peek).clamp(0, 1),
    );
  }

  /// Lifts the body by [height] (fraction of body height); a little stretch
  /// while airborne keeps the hop soft.
  WallyPose withHop(double height, {double? wink}) => WallyPose(
    dy: dy - height,
    tilt: tilt,
    squashX: squashX - height * 0.4,
    squashY: squashY + height * 0.6,
    eyeDx: eyeDx,
    eyeDy: eyeDy,
    eyeScaleY: eyeScaleY,
    lid: lid,
    wink: wink ?? this.wink,
    brows: brows,
    paws: paws,
    peek: peek,
  );
}

class _WallyPainter extends CustomPainter {
  _WallyPainter({
    required this.pose,
    required this.eyeColor,
    required this.bodyColor,
    required this.pawColor,
  });

  final WallyPose pose;
  final Color eyeColor;
  final Color bodyColor;
  final Color pawColor;

  // Body box inside the square: 80 % wide, Onee's 699:643 aspect, resting on
  // a baseline at 94 % so there is headroom for hops.
  static const double _bodyWidth = 0.80;
  static const double _bodyAspect = 643 / 699;
  static const double _baseline = 0.94;

  // Eye geometry from the Onee export, as fractions of the body box.
  static const double _eyeLeftX = 0.340;
  static const double _eyeRightX = 0.6595;
  static const double _eyeY = 0.603;
  static const double _eyeW = 0.1245;
  static const double _eyeH = 0.3126;

  // Right half of the silhouette, top to bottom: (y, half-width), each as a
  // fraction of the body box, measured from onee.png.
  static const List<(double, double)> _profile = [
    (0.000, 0.000),
    (0.004, 0.040),
    (0.034, 0.150),
    (0.096, 0.2525),
    (0.159, 0.3197),
    (0.221, 0.3712),
    (0.283, 0.4099),
    (0.345, 0.4428),
    (0.407, 0.4685),
    (0.470, 0.4886),
    (0.532, 0.4986),
    (0.594, 0.5000),
    (0.656, 0.4986),
    (0.718, 0.4900),
    (0.781, 0.4742),
    (0.843, 0.4428),
    (0.905, 0.3877),
    (0.967, 0.2718),
    (0.992, 0.1388),
    (1.000, 0.000),
  ];

  static Path _bodyPath(double w, double h) {
    final right = [for (final (y, x) in _profile) Offset(w / 2 + x * w, y * h)];
    final left = [
      for (final (y, x) in _profile.reversed.skip(1).take(_profile.length - 2))
        Offset(w / 2 - x * w, y * h),
    ];
    return _catmullRomClosed([...right, ...left]);
  }

  static Path _catmullRomClosed(List<Offset> p) {
    final n = p.length;
    final path = Path()..moveTo(p[0].dx, p[0].dy);
    for (var i = 0; i < n; i++) {
      final p0 = p[(i - 1 + n) % n];
      final p1 = p[i];
      final p2 = p[(i + 1) % n];
      final p3 = p[(i + 2) % n];
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * _bodyWidth;
    final h = w * _bodyAspect;
    final left = (size.width - w) / 2;
    final top = size.height * _baseline - h;

    canvas.save();
    // Squash and tilt pivot on the bottom centre so Wally stays grounded.
    canvas.translate(size.width / 2, size.height * _baseline + pose.dy * h);
    canvas.rotate(pose.tilt);
    canvas.scale(pose.squashX, pose.squashY);
    canvas.translate(-size.width / 2, -size.height * _baseline);
    canvas.translate(left, top);

    canvas.drawPath(_bodyPath(w, h), Paint()..color = bodyColor);

    final eyePaint = Paint()..color = eyeColor;
    final ew = _eyeW * w;
    final eh = _eyeH * h * pose.eyeScaleY;
    final ey = (_eyeY + pose.eyeDy) * h;
    final exL = (_eyeLeftX + pose.eyeDx) * w;
    final exR = (_eyeRightX + pose.eyeDx) * w;

    _drawEye(canvas, Offset(exL, ey), ew, eh, eyePaint, 0);
    // Squinting: shorter and a touch wider, so it still reads as an eye.
    _drawEye(
      canvas,
      Offset(exR, ey),
      ew * (1 + 0.35 * pose.peek),
      eh * (1 - 0.5 * pose.peek),
      eyePaint,
      pose.wink,
    );

    if (pose.lid > 0) {
      final lidPaint = Paint()..color = bodyColor;
      for (final x in [exL, exR]) {
        canvas.drawRect(
          Rect.fromLTRB(
            x - ew,
            ey - eh / 2 - 1,
            x + ew,
            ey - eh / 2 + eh * pose.lid,
          ),
          lidPaint,
        );
      }
    }

    if (pose.brows > 0) {
      _drawBrows(canvas, exL, exR, ey - eh / 2, ew);
    }

    if (pose.paws > 0) _drawPaws(canvas, exL, exR, ey, w, h);

    canvas.restore();
  }

  void _drawEye(
    Canvas canvas,
    Offset c,
    double ew,
    double eh,
    Paint paint,
    double wink,
  ) {
    if (wink < 1) {
      final pill = RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: ew, height: eh * (1 - wink)),
        Radius.circular(ew / 2),
      );
      canvas.drawRRect(pill, paint);
    }
    if (wink > 0) {
      final arc = Path()
        ..moveTo(c.dx - ew * 0.95, c.dy + ew * 0.35)
        ..quadraticBezierTo(
          c.dx,
          c.dy - ew * 1.05,
          c.dx + ew * 0.95,
          c.dy + ew * 0.35,
        );
      canvas.drawPath(
        arc,
        Paint()
          ..color = paint.color.withValues(alpha: wink)
          ..style = PaintingStyle.stroke
          ..strokeWidth = ew * 0.62
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawBrows(
    Canvas canvas,
    double exL,
    double exR,
    double eyeTop,
    double ew,
  ) {
    final brow = Paint()
      ..color = eyeColor.withValues(alpha: pose.brows)
      ..style = PaintingStyle.stroke
      ..strokeWidth = ew * 0.42
      ..strokeCap = StrokeCap.round;
    final y = eyeTop - ew * 0.75;
    // Inner ends lifted: attentive, not angry.
    canvas.drawLine(
      Offset(exL - ew * 0.6, y + ew * 0.1),
      Offset(exL + ew * 0.55, y - ew * 0.3),
      brow,
    );
    canvas.drawLine(
      Offset(exR + ew * 0.6, y + ew * 0.1),
      Offset(exR - ew * 0.55, y - ew * 0.3),
      brow,
    );
  }

  void _drawPaws(
    Canvas canvas,
    double exL,
    double exR,
    double ey,
    double w,
    double h,
  ) {
    // Paws rise from below the body edge and rest over the eyes.
    final t = pose.paws;
    final restY = ey + h * 0.01;
    final startY = h * 1.12;
    final y = lerpDouble(startY, restY, t) ?? restY;
    final pawW = w * 0.27;
    final pawH = h * 0.36;
    final paint = Paint()..color = pawColor.withValues(alpha: t.clamp(0, 1));
    // The lowered paw rests, smaller, on the cheek under the eye it uncovered.
    for (final (x, lowered) in [
      (exL - w * 0.01, 0.0),
      (exR + w * 0.03, pose.peek),
    ]) {
      final size = 1 - 0.3 * lowered;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, y + h * 0.215 * lowered),
            width: pawW * size,
            height: pawH * size,
          ),
          Radius.circular(pawW * size / 2),
        ),
        paint,
      );
    }
  }

  @override
  // Rebuilt only by the AnimatedBuilder, i.e. when something moved.
  bool shouldRepaint(covariant _WallyPainter old) => true;
}
