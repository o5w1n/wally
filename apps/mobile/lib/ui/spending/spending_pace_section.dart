import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../domain/spending_pace.dart';
import '../theme/wally_theme.dart';

/// This cycle's spending so far against the usual (spec §7.6). The figures
/// under the lines say everything the lines do (CHR-2).
class SpendingPaceSection extends StatelessWidget {
  const SpendingPaceSection({
    super.key,
    required this.pace,
    required this.startUtcMs,
    required this.dayCount,
    required this.blur,
  });

  final SpendingPace pace;
  final int startUtcMs;
  final int dayCount;
  final bool blur;

  static const double _chartHeight = 120;

  ({String text, String spoken}) get _summary {
    final day = 'by day ${pace.dayNumber}';
    if (!pace.hasUsual) {
      const text = 'Your usual pace appears after one full cycle';
      return (text: text, spoken: text);
    }
    final direction = switch (pace.verdict) {
      PaceVerdict.usual => null,
      PaceVerdict.more => 'more',
      PaceVerdict.less => 'less',
    };
    if (direction == null) {
      return (text: 'About your usual', spoken: 'About your usual');
    }
    if (blur) {
      final text = 'Spent $direction than usual $day';
      return (text: text, spoken: text);
    }
    // Whole cedis: the exact figures are under the chart.
    final gap = pace.differencePesewas.abs() ~/ 100 * 100;
    return (
      text:
          '${Money.formatGhs(gap, trimZeroDecimals: true)} '
          '$direction than usual $day',
      spoken: '${spokenCedis(gap)} $direction than usual $day',
    );
  }

  String _dayMonth(int index) {
    final parts = AccraTime.formatShortDate(
      startUtcMs + index * Duration.millisecondsPerDay,
    ).split(' ');
    return '${parts[0]} ${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: semantic.mutedText,
    );
    final summary = _summary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text('Your pace', style: muted)),
          const SizedBox(height: 4),
          Text(
            summary.text,
            key: const ValueKey('spending_pace_summary'),
            semanticsLabel: summary.spoken,
            style: pace.hasUsual
                ? theme.textTheme.titleMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  )
                : muted,
          ),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: Column(
              children: [
                CustomPaint(
                  key: const ValueKey('spending_pace_chart'),
                  size: const Size(double.infinity, _chartHeight),
                  painter: _PacePainter(
                    pace: pace,
                    dayCount: dayCount,
                    soFarColor: brand.primaryFill,
                    usualColor: semantic.mutedText,
                    pageColor: brand.page,
                    baselineColor: brand.ink.withValues(alpha: 0.16),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final day in [0, dayCount - 1])
                      Text(_dayMonth(day), style: muted),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _PaceFigure(
            key: const ValueKey('spending_pace_so_far'),
            color: brand.primaryFill,
            dashed: false,
            name: 'This cycle',
            pesewas: pace.soFarPesewas,
            blur: blur,
          ),
          if (pace.hasUsual) ...[
            const SizedBox(height: 8),
            _PaceFigure(
              key: const ValueKey('spending_pace_usual'),
              color: semantic.mutedText,
              dashed: true,
              name: 'Usual by day ${pace.dayNumber}',
              note: pace.pastCycles == 1
                  ? 'From your last cycle'
                  : 'Average of your last ${pace.pastCycles} cycles',
              pesewas: pace.usualByTodayPesewas,
              blur: blur,
            ),
          ],
        ],
      ),
    );
  }
}

/// One line's sample, name and exact amount.
class _PaceFigure extends StatelessWidget {
  const _PaceFigure({
    super.key,
    required this.color,
    required this.dashed,
    required this.name,
    this.note,
    required this.pesewas,
    required this.blur,
  });

  /// Text scale at which the amount moves under the name (A11Y-5).
  static const double _stackedTextScale = 1.5;

  final Color color;
  final bool dashed;
  final String name;
  final String? note;
  final int pesewas;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stacked =
        MediaQuery.textScalerOf(context).scale(1) >= _stackedTextScale;
    final amount = WallyMoneyText(
      pesewas,
      blurred: blur,
      style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
    );
    return MergeSemantics(
      child: Row(
        children: [
          CustomPaint(
            size: const Size(24, 12),
            painter: _SamplePainter(color: color, dashed: dashed),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: theme.textTheme.bodyLarge),
                if (stacked) amount,
                if (note != null)
                  Text(
                    note!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: WallyTheme.semanticOf(context).mutedText,
                    ),
                  ),
              ],
            ),
          ),
          if (!stacked) ...[const SizedBox(width: 12), amount],
        ],
      ),
    );
  }
}

const double _soFarWidth = 3;
const double _usualWidth = 2;

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _drawDashed(Canvas canvas, Path path, Color color) {
  const dash = 5.0;
  const gap = 5.0;
  final paint = _stroke(color, _usualWidth);
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += dash + gap) {
      canvas.drawPath(metric.extractPath(at, at + dash), paint);
    }
  }
}

class _SamplePainter extends CustomPainter {
  const _SamplePainter({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(1, size.height / 2)
      ..lineTo(size.width - 1, size.height / 2);
    if (dashed) {
      _drawDashed(canvas, path, color);
    } else {
      canvas.drawPath(path, _stroke(color, _soFarWidth));
    }
  }

  @override
  bool shouldRepaint(covariant _SamplePainter old) =>
      old.color != color || old.dashed != dashed;
}

class _PacePainter extends CustomPainter {
  const _PacePainter({
    required this.pace,
    required this.dayCount,
    required this.soFarColor,
    required this.usualColor,
    required this.pageColor,
    required this.baselineColor,
  });

  final SpendingPace pace;
  final int dayCount;
  final Color soFarColor;
  final Color usualColor;
  final Color pageColor;
  final Color baselineColor;

  static const double _dotRadius = 5;

  @override
  void paint(Canvas canvas, Size size) {
    // Room for the dot at the top and the baseline at the bottom.
    const top = _dotRadius + 2;
    final base = size.height - 1;
    canvas.drawLine(
      Offset(0, base),
      Offset(size.width, base),
      Paint()..color = baselineColor,
    );

    final peak = [...pace.soFar, ...pace.usual].fold<int>(1, math.max);
    // Days sit where the bars above have them: in the middle of their slot.
    Offset point(List<int> values, int day) => Offset(
      (day + 0.5) * size.width / dayCount,
      base - (base - top) * math.max(0, values[day]) / peak,
    );
    Path line(List<int> values) {
      final path = Path();
      for (var day = 0; day < values.length; day++) {
        final at = point(values, day);
        day == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
      }
      return path;
    }

    if (pace.hasUsual) _drawDashed(canvas, line(pace.usual), usualColor);
    canvas.drawPath(line(pace.soFar), _stroke(soFarColor, _soFarWidth));
    final today = point(pace.soFar, pace.soFar.length - 1);
    canvas
      ..drawCircle(today, _dotRadius + 2, Paint()..color = pageColor)
      ..drawCircle(today, _dotRadius, Paint()..color = soFarColor);
  }

  @override
  bool shouldRepaint(covariant _PacePainter old) =>
      old.pace != pace ||
      old.dayCount != dayCount ||
      old.soFarColor != soFarColor ||
      old.pageColor != pageColor;
}
