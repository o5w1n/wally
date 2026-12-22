import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../theme/wally_theme.dart';
import 'wally_mascot_mark.dart';
import 'welcome_slides.dart';

/// The welcome step (ONB-5): five slides that show what Wally does before it
/// asks for SMS access. Next walks through them; Skip goes to the disclosure.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _entrance = Duration(milliseconds: 1400);

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: _entrance,
  );
  final PageController _pages = PageController();
  final ScrollController _scroll = ScrollController();
  int _index = 0;
  bool _started = false;

  bool get _isLast => _index == welcomeSlides.length - 1;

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
    _pages.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Fractional slide position, so colour, words and art follow the finger.
  double get _position => _pages.hasClients && _pages.position.haveDimensions
      ? _pages.page ?? _index.toDouble()
      : _index.toDouble();

  void _goTo(int index) {
    if (index < 0 || index >= welcomeSlides.length) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: WallyMotion.slideChange,
        curve: WallyMotion.easeOut,
      );
    }
  }

  void _openDisclosure() => context.go('/onboarding/disclosure');

  void _onPageChanged(int index) {
    HapticFeedback.selectionClick();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlay =
        (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent);

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_index - 1);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlay,
        child: Scaffold(
          key: const ValueKey('onboarding_welcome_screen'),
          backgroundColor: isDark ? brand.surface : brand.stepBadgeBg,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Outside the scroll view, so nothing slides under the clock.
              AnimatedBuilder(
                animation: _pages,
                builder: (context, _) => ColoredBox(
                  color: _sheetColor(context, _position),
                  child: SizedBox(height: MediaQuery.paddingOf(context).top),
                ),
              ),
              // Large text and short phones scroll; otherwise the slide takes
              // whatever height the headline and actions leave.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, viewport) => SingleChildScrollView(
                    controller: _scroll,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: viewport.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _TopSheet(
                                intro: _intro,
                                pages: _pages,
                                position: () => _position,
                                index: _index,
                                onPageChanged: _onPageChanged,
                                onFling: (step) => _goTo(_index + step),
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
                              pages: _pages,
                              position: () => _position,
                              index: _index,
                              isLast: _isLast,
                              onNext: _isLast
                                  ? _openDisclosure
                                  : () => _goTo(_index + 1),
                              onSkip: _openDisclosure,
                            ),
                          ],
                        ),
                      ),
                    ),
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

/// Each slide owns a brand colour; swiping blends one into the next. Dark mode
/// stays on one surface, where butter ink would vanish on butter.
Color _sheetColor(BuildContext context, double position) {
  final brand = WallyTheme.brandOf(context);
  if (Theme.of(context).brightness == Brightness.dark) {
    return brand.raisedSurface;
  }
  final fills = [
    brand.raisedSurface,
    brand.butter,
    brand.blush,
    brand.butter,
    brand.raisedSurface,
  ];
  final at = position.clamp(0.0, fills.length - 1.0);
  final from = at.floor();
  final to = math.min(from + 1, fills.length - 1);
  return Color.lerp(fills[from], fills[to], at - from) ?? fills[from];
}

class _TopSheet extends StatelessWidget {
  const _TopSheet({
    required this.intro,
    required this.pages,
    required this.position,
    required this.index,
    required this.onPageChanged,
    required this.onFling,
  });

  final Animation<double> intro;
  final PageController pages;
  final ValueGetter<double> position;
  final int index;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onFling;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    const radius = BorderRadius.vertical(bottom: Radius.circular(40));

    return AnimatedBuilder(
      animation: pages,
      builder: (context, child) => DecoratedBox(
        decoration: BoxDecoration(
          color: _sheetColor(context, position()),
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: child,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _SlideMinHeight(
                minHeight: MediaQuery.textScalerOf(context).scale(1) > 1.3
                    ? 420
                    : 280,
                child: PageView.builder(
                  key: const ValueKey('welcome_pages'),
                  controller: pages,
                  itemCount: welcomeSlides.length,
                  onPageChanged: onPageChanged,
                  itemBuilder: (context, i) => AnimatedBuilder(
                    animation: pages,
                    builder: (context, _) {
                      final offset = position() - i;
                      if (i == 0) {
                        return ExcludeSemantics(
                          // Cards run past the slide; fade that edge
                          // instead of slicing them.
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (bounds) => const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black,
                                Colors.black,
                                Colors.transparent,
                              ],
                              stops: [0, 0.06, 0.96, 1],
                            ).createShader(bounds),
                            child: _MomentWall(
                              intro: intro,
                              shift: reduceMotion ? 0 : -offset * 48,
                            ),
                          ),
                        );
                      }
                      return WelcomeSlideArt(
                        index: i,
                        arrival: reduceMotion
                            ? 1
                            : (1 - offset.abs()).clamp(0.0, 1.0),
                      );
                    },
                  ),
                ),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onHorizontalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                if (velocity.abs() > 100) onFling(velocity < 0 ? 1 : -1);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.5,
                  child: _SlideWords(
                    pages: pages,
                    position: position,
                    index: index,
                    isHeader: true,
                    builder: (slide) => Text.rich(
                      TextSpan(
                        text: '${slide.lead}\n',
                        children: [
                          TextSpan(
                            text: slide.accent,
                            style: TextStyle(color: brand.primaryFill),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: textTheme.displaySmall?.copyWith(
                        fontSize: 34,
                        height: 1.15,
                        letterSpacing: -0.5,
                        fontWeight: FontWeight.w600,
                        color: brand.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: _Dots(index: index),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stacks every slide's words so the tallest sets the height and the button
/// never moves between slides. Only the current one is read out.
class _SlideWords extends StatelessWidget {
  const _SlideWords({
    required this.pages,
    required this.position,
    required this.index,
    required this.builder,
    this.isHeader = false,
  });

  final PageController pages;
  final ValueGetter<double> position;
  final int index;
  final Widget Function(WelcomeSlideCopy slide) builder;
  final bool isHeader;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pages,
      builder: (context, _) => Stack(
        alignment: Alignment.topCenter,
        children: [
          for (final (i, slide) in welcomeSlides.indexed)
            ExcludeSemantics(
              excluding: i != index,
              child: Opacity(
                // Fades out by the halfway point, so two headlines never
                // overlap.
                opacity: (1 - (position() - i).abs() * 2).clamp(0.0, 1.0),
                child: Semantics(
                  header: isHeader,
                  liveRegion: isHeader,
                  child: builder(slide),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : WallyMotion.contentReveal;
    return Semantics(
      label: 'Step ${index + 1} of ${welcomeSlides.length}',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < welcomeSlides.length; i++)
            AnimatedContainer(
              duration: duration,
              curve: WallyMotion.easeOut,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == index ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == index
                    ? brand.primaryFill
                    : brand.ink.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.reveal,
    required this.pages,
    required this.position,
    required this.index,
    required this.isLast,
    required this.onNext,
    required this.onSkip,
  });

  final Animation<double> reveal;
  final PageController pages;
  final ValueGetter<double> position;
  final int index;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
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
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SlideWords(
                pages: pages,
                position: position,
                index: index,
                builder: (slide) => Text(
                  slide.body,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge?.copyWith(
                    fontSize: 16,
                    height: 1.45,
                    letterSpacing: 0,
                    color: brand.mutedInk,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('welcome_next_button'),
                onPressed: onNext,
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
                child: Text(isLast ? 'Get started' : 'Next'),
              ),
              // Keeps its space on the last slide so Next stays put.
              Visibility(
                visible: !isLast,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: TextButton(
                  key: const ValueKey('welcome_skip_button'),
                  onPressed: onSkip,
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: brand.ink,
                    textStyle: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  child: const Text('Skip'),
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
  /// it moves with a swipe (nearer cards move more).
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
  const _MomentWall({required this.intro, required this.shift});

  final Animation<double> intro;

  /// Horizontal parallax in dp, scaled by each card's depth.
  final double shift;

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
                animation: drop,
                builder: (context, child) => Opacity(
                  opacity: drop.value,
                  child: Transform.translate(
                    offset: Offset(shift * m.at.depth, -72 * (1 - drop.value)),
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
            child: Hero(
              tag: 'wally_onboarding_mascot',
              flightShuttleBuilder: wallyMascotHeroShuttle,
              child: WallyMascotMark(
                size: mascot,
                card2ColorOverride: WallyMascotMark.card2ColorFor(context),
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
        padding: const EdgeInsets.all(4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(16),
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

/// A slide has no natural height: it fills what is left and never asks for
/// more than [minHeight], so the screen's intrinsic sizing can scroll under
/// large text instead of overflowing.
class _SlideMinHeight extends SingleChildRenderObjectWidget {
  const _SlideMinHeight({required this.minHeight, required super.child});

  final double minHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSlideMinHeight(minHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSlideMinHeight renderObject,
  ) => renderObject.minHeight = minHeight;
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

class _RenderSlideMinHeight extends RenderProxyBox {
  _RenderSlideMinHeight(this._minHeight);

  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicHeight(double width) => _minHeight;

  @override
  double computeMaxIntrinsicHeight(double width) => _minHeight;

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;
}
