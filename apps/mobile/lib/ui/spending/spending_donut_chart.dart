import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../domain/category_spending.dart';
import '../theme/category_colors.dart';
import '../theme/wally_theme.dart';

/// Interactive sweeping gapped donut for Spending by category (`motion-spec.md` §4).
class SpendingDonutChart extends StatefulWidget {
  const SpendingDonutChart({
    super.key,
    required this.items,
    required this.totalPesewas,
    required this.selectedCategoryId,
    required this.blurred,
    required this.cardColor,
    required this.animationCycleKey,
    required this.onSliceTap,
    required this.onClearSelection,
  });

  final List<CategorySpendItem> items;
  final int totalPesewas;
  final String? selectedCategoryId;
  final bool blurred;
  final Color cardColor;
  final int animationCycleKey;
  final ValueChanged<CategorySpendItem> onSliceTap;
  final VoidCallback onClearSelection;

  @override
  State<SpendingDonutChart> createState() => _SpendingDonutChartState();
}

class _SpendingDonutChartState extends State<SpendingDonutChart>
    with TickerProviderStateMixin {
  static const double _gapRadians = 3.4 * math.pi / 180;
  static const double _maxLiftDp = 12.0;
  static const double _strokeWidth = 34.0;
  static const double _outerPadding = 16.0;

  late final AnimationController _sweepController;
  late final AnimationController _selectController;
  late final AnimationController _countController;

  String? _previousSelectedId;
  int _countFromPesewas = 0;
  int _countToPesewas = 0;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
    _selectController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: 1.0,
    );
    _countController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
      value: 1.0,
    );
    _countToPesewas = _targetCentrePesewas(widget.selectedCategoryId);
    _countFromPesewas = _countToPesewas;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _sweepController.value = 1.0;
      _selectController.value = 1.0;
      _countController.value = 1.0;
    } else {
      _sweepController.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant SpendingDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (oldWidget.animationCycleKey != widget.animationCycleKey) {
      if (reduceMotion) {
        _sweepController.value = 1.0;
      } else {
        _sweepController.forward(from: 0);
      }
    }

    if (oldWidget.selectedCategoryId != widget.selectedCategoryId ||
        oldWidget.totalPesewas != widget.totalPesewas ||
        oldWidget.blurred != widget.blurred) {
      if (oldWidget.selectedCategoryId != widget.selectedCategoryId) {
        _previousSelectedId = oldWidget.selectedCategoryId;
        if (reduceMotion) {
          _selectController.value = 1.0;
        } else {
          _selectController.forward(from: 0);
        }
      }

      final nextTarget = _targetCentrePesewas(widget.selectedCategoryId);
      final currentDisplay = _currentCountPesewas();
      _countFromPesewas = currentDisplay;
      _countToPesewas = nextTarget;
      if (reduceMotion || widget.blurred) {
        _countFromPesewas = nextTarget;
        _countController.value = 1.0;
      } else if (_countFromPesewas != _countToPesewas) {
        _countController.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _sweepController.dispose();
    _selectController.dispose();
    _countController.dispose();
    super.dispose();
  }

  int _targetCentrePesewas(String? categoryId) {
    if (categoryId == null) return widget.totalPesewas;
    for (final item in widget.items) {
      if (item.category.id == categoryId) return item.amountPesewas;
    }
    return widget.totalPesewas;
  }

  int _currentCountPesewas() {
    final t = Curves.easeOutCubic.transform(_countController.value);
    return _countFromPesewas +
        ((_countToPesewas - _countFromPesewas) * t).round();
  }

  CategorySpendItem? _selectedItem() {
    final id = widget.selectedCategoryId;
    if (id == null) return null;
    for (final item in widget.items) {
      if (item.category.id == id) return item;
    }
    return null;
  }

  List<_DonutSlice> _computeSlices(Brightness brightness) {
    if (widget.items.isEmpty || widget.totalPesewas <= 0) {
      return const [];
    }
    final count = widget.items.length;
    final gap = count > 1 ? _gapRadians : 0.0;
    final totalAvailableSweep = math.max(0.0, 2 * math.pi - count * gap);
    var cursor = -math.pi / 2 + gap / 2;
    final slices = <_DonutSlice>[];

    for (var i = 0; i < count; i++) {
      final item = widget.items[i];
      // Exact integer pesewas converted to radians only at the last step.
      final sweep =
          totalAvailableSweep * (item.amountPesewas / widget.totalPesewas);
      final color = CategoryColors.resolveFill(
        item.category.colorHex,
        brightness,
      );
      slices.add(
        _DonutSlice(
          item: item,
          color: color,
          startAngle: cursor,
          sweepAngle: sweep,
          midAngle: cursor + sweep / 2,
        ),
      );
      cursor += sweep + gap;
    }
    return slices;
  }

  void _handleTap(Offset localPosition, double size, List<_DonutSlice> slices) {
    if (slices.isEmpty) return;
    final center = Offset(size / 2, size / 2);
    final delta = localPosition - center;
    final distance = delta.distance;
    final outerRadius = size / 2 - _outerPadding;
    final innerRadius = outerRadius - _strokeWidth;

    if (distance < innerRadius - 4 || distance > outerRadius + _maxLiftDp + 8) {
      widget.onClearSelection();
      return;
    }

    // Angle measured clockwise from 12 o'clock (-pi / 2) in [0, 2 * pi).
    var angle = math.atan2(delta.dy, delta.dx) + math.pi / 2;
    while (angle < 0) {
      angle += 2 * math.pi;
    }
    while (angle >= 2 * math.pi) {
      angle -= 2 * math.pi;
    }

    final halfGap = slices.length > 1 ? _gapRadians / 2 + 0.01 : 0.0;
    for (final slice in slices) {
      final start = slice.startAngle + math.pi / 2 - halfGap;
      final end = slice.startAngle + slice.sweepAngle + math.pi / 2 + halfGap;
      if (angle >= start && angle <= end) {
        widget.onSliceTap(slice.item);
        return;
      }
    }

    widget.onSliceTap(slices.first.item);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = WallyTheme.semanticOf(context);
    final colors = theme.colorScheme;
    final brightness = theme.brightness;
    final slices = _computeSlices(brightness);
    final selected = _selectedItem();

    Color? selectedCenterColor;
    if (selected != null) {
      final raw = CategoryColors.resolveFill(
        selected.category.colorHex,
        brightness,
      );
      selectedCenterColor = CategoryColors.legibleTextColor(
        raw,
        widget.cardColor,
        brightness,
      );
    }

    final semanticsLabel = selected == null
        ? (widget.blurred
              ? 'Spending by category chart, amounts hidden'
              : 'Spending by category chart, total ${spokenCedis(widget.totalPesewas)}')
        : (widget.blurred
              ? '${selected.category.name} selected, amount hidden, ${selected.percent} percent'
              : '${selected.category.name} selected, ${spokenCedis(selected.amountPesewas)}, ${selected.percent} percent');

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(236.0, constraints.maxWidth);
        final outerRadius = size / 2 - _outerPadding;
        final innerRadius = outerRadius - _strokeWidth;
        final centreBoxSize = math.max(72.0, innerRadius * 2 - 14);

        return Center(
          child: Semantics(
            key: const ValueKey('spending_donut_chart'),
            label: semanticsLabel,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) =>
                  _handleTap(details.localPosition, size, slices),
              child: SizedBox.square(
                dimension: size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ExcludeSemantics(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([
                          _sweepController,
                          _selectController,
                        ]),
                        builder: (context, _) {
                          return CustomPaint(
                            size: Size.square(size),
                            painter: _DonutPainter(
                              slices: slices,
                              selectedCategoryId: widget.selectedCategoryId,
                              previousSelectedId: _previousSelectedId,
                              sweepProgress: Curves.easeOutCubic.transform(
                                _sweepController.value,
                              ),
                              selectProgress: _selectController.value,
                              strokeWidth: _strokeWidth,
                              outerPadding: _outerPadding,
                              maxLiftDp: _maxLiftDp,
                            ),
                          );
                        },
                      ),
                    ),
                    IgnorePointer(
                      child: SizedBox.square(
                        dimension: centreBoxSize,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AnimatedBuilder(
                              animation: _countController,
                              builder: (context, _) {
                                final displayPesewas = widget.blurred
                                    ? 0
                                    : _currentCountPesewas();
                                final moneyText = widget.blurred
                                    ? 'GH₵ ••••'
                                    : Money.formatGhs(
                                        displayPesewas,
                                        trimZeroDecimals: true,
                                      );

                                if (selected == null) {
                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // A long total shrinks rather than breaking mid-number.
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          moneyText,
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.headlineSmall
                                              ?.copyWith(
                                                fontSize: 24,
                                                fontWeight: FontWeight.w600,
                                                color: colors.onSurface,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'By category',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: semantic.mutedText,
                                            ),
                                      ),
                                    ],
                                  );
                                }

                                return ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: centreBoxSize,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        categoryIconData(
                                          selected.category.icon,
                                        ),
                                        size: 20,
                                        color: selectedCenterColor,
                                      ),
                                      const SizedBox(height: 2),
                                      // A long total shrinks rather than breaking mid-number.
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          moneyText,
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.titleLarge
                                              ?.copyWith(
                                                fontSize: 22,
                                                fontWeight: FontWeight.w600,
                                                color: selectedCenterColor,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        selected.category.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: colors.onSurface,
                                            ),
                                      ),
                                      Text(
                                        '${selected.percent}%',
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: semantic.mutedText,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DonutSlice {
  const _DonutSlice({
    required this.item,
    required this.color,
    required this.startAngle,
    required this.sweepAngle,
    required this.midAngle,
  });

  final CategorySpendItem item;
  final Color color;
  final double startAngle;
  final double sweepAngle;
  final double midAngle;
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.slices,
    required this.selectedCategoryId,
    required this.previousSelectedId,
    required this.sweepProgress,
    required this.selectProgress,
    required this.strokeWidth,
    required this.outerPadding,
    required this.maxLiftDp,
  });

  final List<_DonutSlice> slices;
  final String? selectedCategoryId;
  final String? previousSelectedId;
  final double sweepProgress;
  final double selectProgress;
  final double strokeWidth;
  final double outerPadding;
  final double maxLiftDp;

  @override
  void paint(Canvas canvas, Size size) {
    if (slices.isEmpty || sweepProgress <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final ringRadius = size.width / 2 - outerPadding - strokeWidth / 2;
    if (ringRadius <= 0) return;

    final dimCurve = Curves.easeOutCubic.transform(
      (selectProgress / 0.75).clamp(0.0, 1.0),
    );
    final liftIn = Curves.easeOutBack.transform(selectProgress.clamp(0.0, 1.0));
    final liftOut =
        1.0 - Curves.easeOutCubic.transform(selectProgress.clamp(0.0, 1.0));
    final hasSelection = selectedCategoryId != null;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final sweepLimit = -math.pi / 2 + 2 * math.pi * sweepProgress;

    for (final slice in slices) {
      if (slice.startAngle >= sweepLimit) continue;
      final visibleEnd = math.min(
        slice.startAngle + slice.sweepAngle,
        sweepLimit,
      );
      final visibleSweep = visibleEnd - slice.startAngle;
      if (visibleSweep <= 0.002) continue;

      final isSelected = slice.item.category.id == selectedCategoryId;
      final wasSelected = slice.item.category.id == previousSelectedId;

      final lift = isSelected
          ? maxLiftDp * liftIn
          : (wasSelected ? maxLiftDp * liftOut : 0.0);

      double opacity = 1.0;
      if (hasSelection) {
        if (isSelected) {
          opacity = previousSelectedId != null ? 0.45 + 0.55 * dimCurve : 1.0;
        } else if (wasSelected) {
          opacity = 1.0 - 0.55 * dimCurve;
        } else {
          opacity = previousSelectedId != null ? 0.45 : (1.0 - 0.55 * dimCurve);
        }
      } else if (previousSelectedId != null) {
        opacity = wasSelected ? 1.0 : (0.45 + 0.55 * dimCurve);
      }

      final offset = lift == 0.0
          ? Offset.zero
          : Offset(
              math.cos(slice.midAngle) * lift,
              math.sin(slice.midAngle) * lift,
            );

      paint.color = slice.color.withValues(alpha: opacity.clamp(0.0, 1.0));
      canvas.drawArc(
        Rect.fromCircle(center: center + offset, radius: ringRadius),
        slice.startAngle,
        visibleSweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.slices != slices ||
        oldDelegate.selectedCategoryId != selectedCategoryId ||
        oldDelegate.previousSelectedId != previousSelectedId ||
        oldDelegate.sweepProgress != sweepProgress ||
        oldDelegate.selectProgress != selectProgress;
  }
}
