import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../shared/wally_mascot.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';

/// Words for one welcome slide. [accent] is the emphasised end of the headline.
typedef WelcomeSlideCopy = ({String lead, String accent, String body});

const List<WelcomeSlideCopy> welcomeSlides = [
  (
    lead: 'Your MoMo,',
    accent: 'sorted',
    body: 'Your MTN MoMo alerts, turned into a clear record. No account needed',
  ),
  (
    lead: 'Every alert,',
    accent: 'written down',
    body: 'Sends, airtime, bills and cash out are logged for you',
  ),
  (
    lead: 'Know what\'s',
    accent: 'safe today',
    body: 'Safe\u2011to\u2011Spend is what\'s left of your budget, shared over the days left',
  ),
  (
    lead: 'Sort once,',
    accent: 'Wally remembers',
    body: 'Say what a send was for. Next time, Wally can file it for you',
  ),
  (
    lead: 'What Wally',
    accent: 'can and can\'t do',
    body: 'Cash you spend by hand is quick to add with the + button',
  ),
];

/// Every illustration is laid out at this width and scaled whole to fit the
/// slide, so nothing overflows on a short phone.
const double _artWidth = 312;

/// Illustration for slides 2 to 5. [arrival] runs 0 to 1 as the slide comes
/// into view under the finger, so its parts settle in step with the swipe.
class WelcomeSlideArt extends StatelessWidget {
  const WelcomeSlideArt({
    super.key,
    required this.index,
    required this.arrival,
  });

  final int index;
  final double arrival;

  @override
  Widget build(BuildContext context) {
    final art = switch (index) {
      1 => _AlertToLedgerArt(arrival: arrival),
      2 => _SafeToSpendArt(arrival: arrival),
      3 => _SortOnceArt(arrival: arrival),
      _ => _LimitsArt(arrival: arrival),
    };
    // The limits are information, so they grow with the user's text size and
    // stay readable to TalkBack. The rest only pictures the headline.
    final sized = index == 4
        ? MediaQuery.withClampedTextScaling(maxScaleFactor: 1.5, child: art)
        : ExcludeSemantics(child: MediaQuery.withNoTextScaling(child: art));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Center(
        child: SizedBox(
          width: _artWidth * 1.25,
          child: FittedBox(
            child: SizedBox(width: _artWidth, child: sized),
          ),
        ),
      ),
    );
  }
}

class _Arrive extends StatelessWidget {
  const _Arrive({required this.arrival, required this.order, this.child});

  final double arrival;
  final int order;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final start = math.min(order * 0.15, 0.6);
    final t = WallyMotion.easeOut.transform(
      ((arrival - start) / (1 - start)).clamp(0.0, 1.0),
    );
    return Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, 24 * (1 - t)),
        child: WelcomeDrift(order: order, child: child),
      ),
    );
  }
}

/// Runs one slow sway for the slide it wraps each time that slide becomes
/// [active], then rests, so onboarding never moves without end (MAS-4).
class WelcomeDriftScope extends StatefulWidget {
  const WelcomeDriftScope({
    super.key,
    required this.active,
    required this.child,
  });

  final bool active;
  final Widget child;

  @override
  State<WelcomeDriftScope> createState() => _WelcomeDriftScopeState();
}

class _WelcomeDriftScopeState extends State<WelcomeDriftScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sway = AnimationController(
    vsync: this,
    duration: WallyMotion.drift,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sway.value = 1;
    } else if (widget.active && !_sway.isAnimating) {
      _sway.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(WelcomeDriftScope old) {
    super.didUpdateWidget(old);
    if (widget.active &&
        !old.active &&
        !_sway.isAnimating &&
        !MediaQuery.disableAnimationsOf(context)) {
      _sway.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _sway.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _WelcomeSway(sway: _sway, child: widget.child);
}

class _WelcomeSway extends InheritedWidget {
  const _WelcomeSway({required this.sway, required super.child});

  final Animation<double> sway;

  @override
  bool updateShouldNotify(_WelcomeSway old) => old.sway != sway;
}

/// Floats [child] a few pixels inside a [WelcomeDriftScope]. Neighbours with
/// different [order] move out of step.
class WelcomeDrift extends StatelessWidget {
  const WelcomeDrift({super.key, required this.order, this.child});

  static const int _swings = 3;
  static const double _rise = 5;
  static const double _tilt = 0.012;

  final int order;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final sway = context
        .dependOnInheritedWidgetOfExactType<_WelcomeSway>()
        ?.sway;
    if (sway == null) return child ?? const SizedBox.shrink();
    return AnimatedBuilder(
      animation: sway,
      child: RepaintBoundary(child: child),
      builder: (context, child) {
        final t = sway.value;
        // Eases in and dies away, so a slide starts and ends at rest.
        final strength = math.min(t / 0.1, (1 - t) / 0.4).clamp(0.0, 1.0);
        final angle = 2 * math.pi * _swings * t + order * 1.9;
        return Transform.translate(
          offset: Offset(
            _rise * 0.4 * strength * math.cos(angle),
            _rise * strength * math.sin(angle),
          ),
          child: Transform.rotate(
            angle: _tilt * strength * math.cos(angle),
            child: child,
          ),
        );
      },
    );
  }
}

class _ArtCard extends StatelessWidget {
  const _ArtCard({required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? (isDark ? brand.stepBadgeBg : brand.paper),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

TextStyle _text(
  Color color, {
  double size = 16,
  FontWeight weight = FontWeight.w500,
}) => TextStyle(
  fontFamily: 'Montserrat',
  fontSize: size,
  height: 1.3,
  fontWeight: weight,
  color: color,
  fontFeatures: const [FontFeature.tabularFigures()],
);

class _CategoryDisc extends StatelessWidget {
  const _CategoryDisc({
    required this.icon,
    required this.colorHex,
    this.size = 40,
  });

  final String icon;
  final String colorHex;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fill = CategoryColors.resolveFill(
      colorHex,
      Theme.of(context).brightness,
    );
    final brand = WallyTheme.brandOf(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: Icon(
        categoryIconData(icon),
        size: size * 0.5,
        color: fill.computeLuminance() > 0.3 ? brand.charcoal : brand.paper,
      ),
    );
  }
}

const _foodIcon = 'shopping_basket';
const _foodHex = '#044035';

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.icon,
    required this.colorHex,
    required this.name,
    required this.category,
    required this.pesewas,
  });

  final String icon;
  final String colorHex;
  final String name;
  final String category;
  final int pesewas;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    return Row(
      children: [
        _CategoryDisc(icon: icon, colorHex: colorHex),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: _text(brand.ink)),
              Text(category, style: _text(brand.mutedInk, size: 14)),
            ],
          ),
        ),
        Text(
          Money.formatGhs(pesewas),
          style: _text(brand.ink, weight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _AlertToLedgerArt extends StatelessWidget {
  const _AlertToLedgerArt({required this.arrival});

  final double arrival;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Arrive(
          arrival: arrival,
          order: 0,
          child: Padding(
            padding: const EdgeInsets.only(right: 40),
            child: _ArtCard(
              color: brand.deepGreen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MobileMoney',
                    style: _text(brand.onGreenMuted, size: 14),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Payment made for GHS 35.00 to AUNTIE ESI. Current Balance…',
                    style: _text(brand.onGreenInk, size: 14),
                  ),
                ],
              ),
            ),
          ),
        ),
        _Arrive(
          arrival: arrival,
          order: 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Icon(Icons.arrow_downward, size: 24, color: brand.ink),
          ),
        ),
        _Arrive(
          arrival: arrival,
          order: 2,
          child: const _ArtCard(
            child: Column(
              children: [
                _LedgerRow(
                  icon: _foodIcon,
                  colorHex: _foodHex,
                  name: 'Auntie Esi',
                  category: 'Food & Market',
                  pesewas: 3500,
                ),
                SizedBox(height: 12),
                _LedgerRow(
                  icon: 'cell_tower',
                  colorHex: '#8E6BBF',
                  name: 'MTN Airtime',
                  category: 'Airtime & Data',
                  pesewas: 400,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SafeToSpendArt extends StatelessWidget {
  const _SafeToSpendArt({required this.arrival});

  final double arrival;

  static const int _budget = 120000;
  static const int _spent = 72500;
  static const int _daysLeft = 10;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: _text(brand.mutedInk))),
          Text(value, style: _text(brand.ink, weight: FontWeight.w600)),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Arrive(
          arrival: arrival,
          order: 0,
          child: _ArtCard(
            child: Column(
              children: [
                line('Budget', Money.formatGhs(_budget)),
                line('Spent so far', '− ${Money.formatGhs(_spent)}'),
                line('Days left', '÷ $_daysLeft'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Arrive(
          arrival: arrival,
          order: 2,
          child: _ArtCard(
            color: brand.deepGreen,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Safe\u2011to\u2011Spend',
                        style: _text(brand.onGreenMuted, size: 14),
                      ),
                      Text(
                        Money.formatGhs((_budget - _spent) ~/ _daysLeft),
                        style: _text(
                          brand.onGreenInk,
                          size: 34,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text('a day', style: _text(brand.onGreenMuted, size: 14)),
                    ],
                  ),
                ),
                const WallyMascot(size: 72),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SortOnceArt extends StatelessWidget {
  const _SortOnceArt({required this.arrival});

  final double arrival;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    Widget choice(
      String icon,
      String hex,
      String label, {
      bool chosen = false,
    }) => Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: chosen ? brand.subtleTrack : null,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              _CategoryDisc(icon: icon, colorHex: hex, size: 48),
              const SizedBox(height: 4),
              Text(label, style: _text(brand.ink, size: 14)),
            ],
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Arrive(
          arrival: arrival,
          order: 0,
          child: _ArtCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Auntie Esi', style: _text(brand.ink)),
                    ),
                    Text(
                      Money.formatGhs(3500),
                      style: _text(brand.ink, weight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    choice(_foodIcon, _foodHex, 'Food', chosen: true),
                    choice('directions_car', '#F4B942', 'Transport'),
                    choice('card_giftcard', '#C9956B', 'Family'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Arrive(
          arrival: arrival,
          order: 2,
          child: _ArtCard(
            color: brand.deepGreen,
            child: Row(
              children: [
                Icon(Icons.check_circle, size: 24, color: brand.butter),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Always Food & Market for Auntie Esi',
                    style: _text(brand.onGreenInk),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LimitsArt extends StatelessWidget {
  const _LimitsArt({required this.arrival});

  final double arrival;

  @override
  Widget build(BuildContext context) {
    final brand = WallyTheme.brandOf(context);
    Widget group(String title, IconData icon, List<String> lines) => _ArtCard(
      color: brand.stepBadgeBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _text(brand.ink, weight: FontWeight.w600)),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 20, color: brand.primaryFill),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(line, style: _text(brand.ink, size: 14)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Arrive(
          arrival: arrival,
          order: 0,
          child: group('Wally can', Icons.check, const [
            'Read your MTN MoMo alerts',
            'Work with no internet',
          ]),
        ),
        const SizedBox(height: 12),
        _Arrive(
          arrival: arrival,
          order: 2,
          child: group('Wally can\'t', Icons.close, const [
            'Move your money or send SMS',
            'Read bank, Telecel or AT alerts',
            'Back up to the cloud',
          ]),
        ),
      ],
    );
  }
}
