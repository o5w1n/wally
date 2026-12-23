import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/wally_theme.dart';

/// Displays integer [pesewas] with a measured ease-out cubic count-up (`CON-1`, `motion-spec.md` §4).
///
/// Swaps to `GH₵ ••••` in `0 ms` whenever [blurred] is `true` (`CUS-2`, `F-4`),
/// snaps immediately under reduced motion (`A11Y-4`), and never loops.
class WallyAnimatedMoneyText extends StatefulWidget {
  const WallyAnimatedMoneyText(
    this.pesewas, {
    super.key,
    this.blurred = false,
    this.trimZeroDecimals = false,
    this.animateInitial = false,
    this.onInitialAnimated,
    this.duration = WallyMotion.count,
    this.style,
    this.textAlign,
    this.smallPesewas = false,
  });

  final int pesewas;
  final bool blurred;
  final bool trimZeroDecimals;
  final bool animateInitial;
  final VoidCallback? onInitialAnimated;
  final Duration duration;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool smallPesewas;

  @override
  State<WallyAnimatedMoneyText> createState() => _WallyAnimatedMoneyTextState();
}

class _WallyAnimatedMoneyTextState extends State<WallyAnimatedMoneyText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _fromPesewas;
  late int _toPesewas;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _fromPesewas = widget.pesewas;
    _toPesewas = widget.pesewas;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (widget.animateInitial &&
        !widget.blurred &&
        !reduceMotion &&
        widget.pesewas != 0) {
      _fromPesewas = 0;
      _toPesewas = widget.pesewas;
      _controller.forward(from: 0);
      final onInitial = widget.onInitialAnimated;
      if (onInitial != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => onInitial());
      }
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant WallyAnimatedMoneyText oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (widget.blurred) {
      _fromPesewas = widget.pesewas;
      _toPesewas = widget.pesewas;
      _controller.value = 1.0;
      return;
    }

    if (oldWidget.blurred && !widget.blurred) {
      _fromPesewas = widget.pesewas;
      _toPesewas = widget.pesewas;
      _controller.value = 1.0;
      return;
    }

    if (oldWidget.pesewas != widget.pesewas) {
      if (reduceMotion) {
        _fromPesewas = widget.pesewas;
        _toPesewas = widget.pesewas;
        _controller.value = 1.0;
      } else {
        _fromPesewas = _currentDisplayPesewas();
        _toPesewas = widget.pesewas;
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _currentDisplayPesewas() {
    final t = WallyMotion.easeOut.transform(_controller.value);
    final basisPoints = (t * 10000).round().clamp(0, 10000);
    return _fromPesewas + ((_toPesewas - _fromPesewas) * basisPoints) ~/ 10000;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.blurred) {
      return WallyMoneyText(
        widget.pesewas,
        blurred: true,
        trimZeroDecimals: widget.trimZeroDecimals,
        style: widget.style,
        textAlign: widget.textAlign,
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return WallyMoneyText(
          _currentDisplayPesewas(),
          blurred: false,
          trimZeroDecimals: widget.trimZeroDecimals,
          style: widget.style,
          textAlign: widget.textAlign,
          smallPesewas: widget.smallPesewas,
        );
      },
    );
  }
}

/// Tactile scale dip (`1.0 -> 0.97` over `90 ms`, spring recovery) for primary buttons & FABs.
///
/// Disabled cleanly when reduced motion is enabled (`A11Y-4`, ink ripple only).
class WallyTactilePress extends StatefulWidget {
  const WallyTactilePress({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  State<WallyTactilePress> createState() => _WallyTactilePressState();
}

class _WallyTactilePressState extends State<WallyTactilePress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      value: 1.0,
      lowerBound: 0.90,
      upperBound: 1.08,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDown(PointerDownEvent _) {
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) return;
    _controller.animateTo(
      0.97,
      duration: WallyMotion.pressDown,
      curve: WallyMotion.easeOut,
    );
  }

  void _onRelease([PointerEvent? _]) {
    if (!mounted) return;
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      return;
    }
    _controller.animateWith(
      SpringSimulation(WallyMotion.pressSpring, _controller.value, 1.0, 0.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onDown,
      onPointerUp: _onRelease,
      onPointerCancel: _onRelease,
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) =>
            Transform.scale(scale: _controller.value, child: child),
      ),
    );
  }
}

/// First-load vertical rise + fade ([WallyMotion.standard] a row, staggered, capped at 8 rows).
class WallyStaggeredEntrance extends StatelessWidget {
  const WallyStaggeredEntrance({
    super.key,
    required this.controller,
    required this.index,
    required this.child,
  });

  static const int maxStaggeredRows = 8;

  /// How long a controller needs for [rows] rows to arrive.
  static Duration durationFor(int rows) =>
      WallyMotion.standard + WallyMotion.rowStagger * (rows - 1);

  final AnimationController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (index >= maxStaggeredRows ||
        controller.value == 1 ||
        MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final totalMs = controller.duration?.inMilliseconds ?? 1;
    final start = (WallyMotion.rowStagger.inMilliseconds * index) / totalMs;
    final end =
        (WallyMotion.rowStagger.inMilliseconds * index +
            WallyMotion.standard.inMilliseconds) /
        totalMs;
    final anim = CurvedAnimation(
      parent: controller,
      curve: Interval(
        start.clamp(0.0, 1.0),
        end.clamp(0.0, 1.0),
        curve: WallyMotion.easeOut,
      ),
    );
    return AnimatedBuilder(
      animation: anim,
      child: child,
      builder: (context, child) {
        final t = anim.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Lets the content below glide when [child] grows, shrinks or goes away,
/// instead of jumping (`A11Y-4`: instant under reduced motion).
class WallySizeChange extends StatelessWidget {
  const WallySizeChange({
    super.key,
    this.alignment = Alignment.topCenter,
    required this.child,
  });

  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: WallyMotion.standard,
      curve: WallyMotion.easeOut,
      alignment: alignment,
      child: child,
    );
  }
}
