import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/accra_time.dart';
import '../../domain/month_strip.dart';
import '../theme/wally_theme.dart';

/// Every day of the month as a bar: days gone are solid, today is orange, and
/// days to come are outlined at what each has left to spend.
///
/// Tap or drag to pick a day. A day is only about 10 dp wide, so the whole
/// strip is one control for TalkBack, and the screen beside it offers buttons
/// that step a day at a time (A11Y-2).
class MonthStrip extends StatelessWidget {
  const MonthStrip({
    super.key,
    required this.data,
    required this.selected,
    required this.semanticsLabel,
    required this.describeDay,
    required this.onPick,
    this.onPickEnd,
  });

  final MonthStripData data;
  final int? selected;
  final String semanticsLabel;

  /// What TalkBack says for a day, e.g. "Tue, 22 Dec, 45 cedis out".
  final String Function(int index) describeDay;
  final ValueChanged<int> onPick;

  /// The finger lifted after a tap or drag.
  final VoidCallback? onPickEnd;

  static const double barsHeight = 64;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final labelStyle = theme.textTheme.bodySmall?.copyWith(
      color: semantic.mutedText,
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final current = selected ?? data.lastPickable.clamp(0, _anchor);

    void pick(int index) {
      final day = index.clamp(0, data.lastPickable);
      if (day == selected) return;
      HapticFeedback.selectionClick();
      onPick(day);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = constraints.maxWidth / data.outPesewas.length;
        void pickAt(Offset position) => pick((position.dx / slot).floor());

        return Semantics(
          container: true,
          slider: true,
          label: semanticsLabel,
          value: describeDay(current),
          increasedValue: current < data.lastPickable
              ? describeDay(current + 1)
              : null,
          decreasedValue: current > 0 ? describeDay(current - 1) : null,
          onIncrease: current < data.lastPickable
              ? () => pick(current + 1)
              : null,
          onDecrease: current > 0 ? () => pick(current - 1) : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (d) {
              pickAt(d.localPosition);
              onPickEnd?.call();
            },
            onHorizontalDragStart: (d) => pickAt(d.localPosition),
            onHorizontalDragUpdate: (d) => pickAt(d.localPosition),
            onHorizontalDragEnd: (_) => onPickEnd?.call(),
            child: TweenAnimationBuilder<double>(
              key: ValueKey(data.startUtcMs),
              tween: Tween(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : WallyMotion.count,
              curve: WallyMotion.easeOut,
              builder: (context, grown, _) => CustomPaint(
                size: Size(
                  constraints.maxWidth,
                  barsHeight + 4 + scaler.scale(16),
                ),
                painter: _MonthStripPainter(
                  data: data,
                  selected: selected,
                  grown: grown,
                  spentColor: _spentColor,
                  todayColor: brand.accentFill,
                  selectedColor: brand.primaryFill,
                  selectedTrack: brand.inset,
                  pageColor: brand.page,
                  labelStyle: labelStyle ?? const TextStyle(),
                  todayLabelColor: theme.colorScheme.onSurface,
                  textScaler: scaler,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  int get _anchor =>
      data.todayIndex >= 0 ? data.todayIndex : data.outPesewas.length - 1;

  /// 3.7:1 on the white page and 5:1 on the dark one.
  static const Color _spentColor = Color(0xFF5D8C84);
}

class _MonthStripPainter extends CustomPainter {
  _MonthStripPainter({
    required this.data,
    required this.selected,
    required this.grown,
    required this.spentColor,
    required this.todayColor,
    required this.selectedColor,
    required this.selectedTrack,
    required this.pageColor,
    required this.labelStyle,
    required this.todayLabelColor,
    required this.textScaler,
  });

  final MonthStripData data;
  final int? selected;
  final double grown;
  final Color spentColor;
  final Color todayColor;
  final Color selectedColor;
  final Color selectedTrack;
  final Color pageColor;
  final TextStyle labelStyle;
  final Color todayLabelColor;
  final TextScaler textScaler;

  static const double _emptyDayHeight = 3;
  static const double _minBarHeight = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final count = data.outPesewas.length;
    final slot = size.width / count;
    final barWidth = math.max(4.0, slot * 0.62);
    const base = MonthStrip.barsHeight;
    final full = data.fullHeightPesewas;

    double heightOf(int pesewas) => pesewas <= 0 || full <= 0
        ? _emptyDayHeight
        : math.max(
            _minBarHeight,
            base * math.min(pesewas, full) / full * grown,
          );

    for (var i = 0; i < count; i++) {
      final left = i * slot + (slot - barWidth) / 2;
      final picked = i == selected;
      if (picked) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(i * slot - 1, 0, slot + 2, base),
            const Radius.circular(4),
          ),
          Paint()..color = selectedTrack,
        );
      }

      final out = data.outPesewas[i];
      final toCome = data.isToCome(i) && out <= 0;
      final height = heightOf(toCome ? data.dailyAllowance : out);
      final bar = Rect.fromLTWH(left, base - height, barWidth, height);
      final radius = Radius.circular(math.min(barWidth, height) / 2);

      if (toCome) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(bar.deflate(0.7), radius),
          Paint()
            ..color = picked ? selectedColor : spentColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = picked ? 2 : 1.4,
        );
        continue;
      }

      canvas.drawRRect(
        RRect.fromRectAndRadius(bar, radius),
        Paint()
          ..color = picked
              ? selectedColor
              : i == data.todayIndex
              ? todayColor
              : spentColor,
      );
      // A slanted gap marks a day too big to draw to scale.
      if (out > full) {
        canvas.drawLine(
          Offset(left - 2, bar.top + 13),
          Offset(left + barWidth + 2, bar.top + 8),
          Paint()
            ..color = picked ? selectedTrack : pageColor
            ..strokeWidth = 3,
        );
      }
    }
    _paintLabels(canvas, size, slot);
  }

  /// First day, Today and last day. An end label gives way when Today's
  /// needs the room.
  void _paintLabels(Canvas canvas, Size size, double slot) {
    const gap = 8.0;
    final lastIndex = data.outPesewas.length - 1;
    final first = _dayMonth(0);
    final last = _dayMonth(lastIndex);
    final sameMonth = first.split(' ').last == last.split(' ').last;
    final start = _label(first);
    final end = _label(sameMonth ? last.split(' ').first : last);
    const top = MonthStrip.barsHeight + 4;

    var startFits = true;
    var endFits = true;
    if (data.todayIndex >= 0) {
      final today = _label(
        'Today',
        labelStyle.copyWith(
          color: todayLabelColor,
          fontWeight: FontWeight.w600,
        ),
      );
      final x = ((data.todayIndex + 0.5) * slot - today.width / 2).clamp(
        0.0,
        size.width - today.width,
      );
      startFits = start.width + gap <= x;
      endFits = x + today.width + gap <= size.width - end.width;
      today.paint(canvas, Offset(x, top));
      today.dispose();
    }
    if (startFits) start.paint(canvas, const Offset(0, top));
    if (endFits) end.paint(canvas, Offset(size.width - end.width, top));
    start.dispose();
    end.dispose();
  }

  String _dayMonth(int index) {
    final parts = AccraTime.formatShortDate(data.dayStartUtcMs(index))
        .split(' ');
    return '${parts[0]} ${parts[1]}';
  }

  TextPainter _label(String text, [TextStyle? style]) => TextPainter(
    text: TextSpan(text: text, style: style ?? labelStyle),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  @override
  bool shouldRepaint(covariant _MonthStripPainter old) =>
      old.data != data ||
      old.selected != selected ||
      old.grown != grown ||
      old.selectedColor != selectedColor ||
      old.pageColor != pageColor ||
      old.labelStyle != labelStyle ||
      old.textScaler != textScaler;
}
