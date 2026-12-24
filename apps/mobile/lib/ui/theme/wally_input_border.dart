import 'package:material_ui/material_ui.dart';

/// The outline of every text box. It keeps the label inside the box, where
/// [OutlineInputBorder] would set it across the edge and cut a gap for it.
class WallyInputBorder extends OutlineInputBorder {
  const WallyInputBorder({
    super.borderSide,
    super.borderRadius = const BorderRadius.all(Radius.circular(16)),
  });

  @override
  bool get isOutline => false;

  @override
  WallyInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => WallyInputBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  WallyInputBorder scale(double t) => WallyInputBorder(
    borderSide: borderSide.scale(t),
    borderRadius: borderRadius * t,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is WallyInputBorder
      ? WallyInputBorder(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
          borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        )
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b is WallyInputBorder ? b.lerpFrom(this, t) : super.lerpTo(b, t);

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);
}
