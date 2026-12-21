import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../theme/wally_theme.dart';
import 'wally_mascot_mark.dart';

/// One welcome step (ONB-5): a wall of everyday MoMo moments around Wally,
/// one headline, one action. Replaces the four-slide carousel.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  static const Duration _entrance = Duration(milliseconds: 1400);

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: _entrance,
  );
  late final AnimationController _settle = AnimationController.unbounded(
    vsync: this,
  );
  final ValueNotifier<Offset> _drag = ValueNotifier(Offset.zero);
  Offset _released = Offset.zero;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _settle.addListener(() => _drag.value = _released * _settle.value);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
    } else {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _settle.dispose();
    _drag.dispose();
    super.dispose();
  }

  void _onDragStart(DragStartDetails _) {
    _settle.stop();
    HapticFeedback.selectionClick();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final next = _drag.value + details.delta;
    const limit = 48.0;
    final length = next.distance;
    _drag.value = length > limit ? next * (limit / length) : next;
  }

  void _onDragEnd(DragEndDetails _) {
    _released = _drag.value;
    if (MediaQuery.disableAnimationsOf(context)) {
      _drag.value = Offset.zero;
      return;
    }
    // Critically damped: the wall eases home without overshooting.
    const spring = SpringDescription(mass: 1, stiffness: 300, damping: 35);
    _settle.value = 1;
    _settle.animateWith(SpringSimulation(spring, 1, 0, 0));
  }

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlay =
        (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: Scaffold(
        key: const ValueKey('onboarding_welcome_screen'),
        backgroundColor: isDark ? brand.surface : brand.stepBadgeBg,
        // Large text scrolls; otherwise the wall takes whatever height the
        // headline and actions leave.
        body: LayoutBuilder(
          builder: (context, viewport) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: viewport.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _TopSheet(
                        intro: _intro,
                        drag: _drag,
                        onDragStart: _onDragStart,
                        onDragUpdate: _onDragUpdate,
                        onDragEnd: _onDragEnd,
                      ),
                    ),
                    _Actions(
                      reveal: CurvedAnimation(
                        parent: _intro,
                        curve: const Interval(
                          0.6,
                          1,
                          curve: WallyMotion.easeOut,
                        ),
                      ),
                      onGetStarted: () => context.go('/onboarding/disclosure'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopSheet extends StatelessWidget {
  const _TopSheet({
    required this.intro,
    required this.drag,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final Animation<double> intro;
  final ValueListenable<Offset> drag;
  final GestureDragStartCallback onDragStart;
  final GestureDragUpdateCallback onDragUpdate;
  final GestureDragEndCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    const radius = BorderRadius.vertical(bottom: Radius.circular(40));

    return DecoratedBox(
      decoration: BoxDecoration(
        color: brand.raisedSurface,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // Decorative: a toy for the finger, not a control for TalkBack.
                excludeFromSemantics: true,
                onPanStart: onDragStart,
                onPanUpdate: onDragUpdate,
                onPanEnd: onDragEnd,
                child: ExcludeSemantics(
                  // The wall starts below the status bar so its icons never
                  // sit on a card.
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: MediaQuery.paddingOf(context).top,
                    ),
                    child: _WallMinHeight(
                      child: _MomentWall(intro: intro, drag: drag),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 16, 28, 0),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.5,
                child: Column(
                  children: [
                    Text(
                      'Wally',
                      style: textTheme.titleMedium?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: brand.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text.rich(
                      TextSpan(
                        text: 'Your MoMo,\n',
                        children: [
                          TextSpan(
                            text: 'sorted',
                            style: TextStyle(color: brand.primaryFill),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: textTheme.displaySmall?.copyWith(
                        fontSize: 40,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                        color: brand.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: brand.ink.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.reveal, required this.onGetStarted});

  final Animation<double> reveal;
  final VoidCallback onGetStarted;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 16),
      child: AnimatedBuilder(
        animation: reveal,
        builder: (context, child) => Opacity(
          opacity: reveal.value,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - reveal.value)),
            child: child,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Every MoMo alert becomes a clear daily ledger',
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge?.copyWith(
                  fontSize: 16,
                  height: 1.45,
                  color: brand.mutedInk,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const ValueKey('welcome_get_started_button'),
                onPressed: onGetStarted,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  shape: const StadiumBorder(),
                  backgroundColor: brand.primaryFill,
                  foregroundColor: brand.onPrimaryFill,
                  textStyle: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Get started'),
              ),
              const SizedBox(height: 12),
              Text(
                'No accounts · Nothing leaves your phone',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 14,
                  color: brand.mutedInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Moment {
  const _Moment(this.label, this.pesewas, this.icon, this.fill, this.at);

  final String label;
  final int pesewas;
  final IconData icon;
  final _Fill fill;

  /// Card centre as a fraction of the wall, its tilt in degrees, and how far
  /// it follows a drag (nearer cards move more).
  final ({double x, double y, double tilt, double depth}) at;
}

enum _Fill { butter, blush, green }

// x and y place the card's top-left within the wall's free area (0 to 1;
// beyond that it bleeds off the edge). The bottom row stays whole so no card
// is cut by the headline.
const _moments = <_Moment>[
  _Moment('Waakye', 3500, Icons.rice_bowl_outlined, _Fill.butter, (
    x: -0.14,
    y: -0.06,
    tilt: -6,
    depth: 0.5,
  )),
  _Moment('Trotro', 700, Icons.directions_bus_outlined, _Fill.blush, (
    x: 0.5,
    y: -0.16,
    tilt: 4,
    depth: 0.35,
  )),
  _Moment('Light bill', 10000, Icons.bolt_outlined, _Fill.green, (
    x: 1.12,
    y: 0.04,
    tilt: -5,
    depth: 0.6,
  )),
  _Moment('Airtime', 1000, Icons.phone_android_outlined, _Fill.blush, (
    x: -0.12,
    y: 0.5,
    tilt: 5,
    depth: 0.8,
  )),
  _Moment('Makola market', 6450, Icons.storefront_outlined, _Fill.butter, (
    x: 1.12,
    y: 0.56,
    tilt: 6,
    depth: 0.7,
  )),
  _Moment('Kenkey & fish', 2500, Icons.set_meal_outlined, _Fill.green, (
    x: 0.16,
    y: 0.96,
    tilt: -3,
    depth: 1,
  )),
  _Moment('Taxi to Osu', 4850, Icons.local_taxi_outlined, _Fill.butter, (
    x: 0.86,
    y: 0.94,
    tilt: 4,
    depth: 0.9,
  )),
];

class _MomentWall extends StatelessWidget {
  const _MomentWall({required this.intro, required this.drag});

  final Animation<double> intro;
  final ValueListenable<Offset> drag;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final card = _wallCardSize(box.maxWidth, box.maxHeight);
        final mascot = card * 1.05;

        Offset topLeftOf(double fx, double fy, double size) =>
            Offset((box.maxWidth - size) * fx, (box.maxHeight - size) * fy);

        final children = <Widget>[];
        for (var i = 0; i < _moments.length; i++) {
          final m = _moments[i];
          final at = topLeftOf(m.at.x, m.at.y, card);
          final start = i * 0.06;
          final drop = CurvedAnimation(
            parent: intro,
            curve: Interval(start, start + 0.45, curve: WallyMotion.easeOut),
          );
          children.add(
            Positioned(
              left: at.dx,
              top: at.dy,
              width: card,
              height: card,
              child: AnimatedBuilder(
                animation: Listenable.merge([drop, drag]),
                builder: (context, child) => Opacity(
                  opacity: drop.value,
                  child: Transform.translate(
                    offset:
                        Offset(0, -72 * (1 - drop.value)) +
                        drag.value * m.at.depth,
                    child: child,
                  ),
                ),
                child: Transform.rotate(
                  angle: m.at.tilt * math.pi / 180,
                  child: card < _cardLayoutSize
                      ? FittedBox(
                          child: SizedBox.square(
                            dimension: _cardLayoutSize,
                            child: _MomentCard(moment: m),
                          ),
                        )
                      : _MomentCard(moment: m),
                ),
              ),
            ),
          );
        }

        // Wally stands in the middle as he is: his mark is already a stack of
        // cards, so it gets no frame of its own.
        final at = topLeftOf(0.5, 0.46, mascot);
        children.add(
          Positioned(
            left: at.dx,
            top: at.dy,
            width: mascot,
            height: mascot,
            child: ValueListenableBuilder<Offset>(
              valueListenable: drag,
              builder: (context, offset, child) =>
                  Transform.translate(offset: offset * 0.25, child: child),
              child: Hero(
                tag: 'wally_onboarding_mascot',
                flightShuttleBuilder: wallyMascotHeroShuttle,
                child: WallyMascotMark(size: mascot),
              ),
            ),
          ),
        );

        return Stack(clipBehavior: Clip.hardEdge, children: children);
      },
    );
  }
}

class _CardFrame extends StatelessWidget {
  const _CardFrame({required this.fill, required this.child});

  final Color fill;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final frame = isDark
        ? Color.lerp(brand.raisedSurface, brand.paper, 0.12)!
        : brand.paper;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: frame,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(18),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _MomentCard extends StatelessWidget {
  const _MomentCard({required this.moment});

  final _Moment moment;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final (fill, ink) = switch (moment.fill) {
      _Fill.butter => (brand.butter, brand.charcoal),
      _Fill.blush => (brand.blush, brand.charcoal),
      _Fill.green => (brand.deepGreen, brand.paper),
    };

    return _CardFrame(
      fill: fill,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: MediaQuery.withNoTextScaling(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(moment.icon, size: 24, color: ink),
              const Spacer(),
              Text(
                moment.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: ink.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  Money.formatGhs(moment.pesewas),
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The wall has no natural height: it fills what is left and never asks for
/// more than a small minimum, so the screen's intrinsic sizing can scroll
/// under large text instead of overflowing.
class _WallMinHeight extends SingleChildRenderObjectWidget {
  const _WallMinHeight({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWallMinHeight();
}

/// Cards are laid out at least this big; smaller walls scale them down whole.
const double _cardLayoutSize = 104;

const double _minWallCard = 60;

/// Wally and the cards sit at fractions of the wall's height and overlap
/// below about 3.2 cards, so cards shrink with a short wall.
const double _wallHeightInCards = 3.2;

/// Card side for a wall [width] wide and [height] tall.
double _wallCardSize(double width, double height) => math
    .min(width * 0.36, height / _wallHeightInCards)
    .clamp(_minWallCard, 150.0);

class _RenderWallMinHeight extends RenderProxyBox {
  /// The floor before large text scrolls instead of squeezing the wall.
  static const double _minHeight = 200;

  @override
  double computeMinIntrinsicHeight(double width) => _minHeight;

  @override
  double computeMaxIntrinsicHeight(double width) => _minHeight;

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;
}
