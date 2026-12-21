import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:wally_parser/wally_parser.dart';

import '../../core/accra_time.dart';
import '../../domain/category_spending.dart';
import '../theme/wally_theme.dart';

/// 14-day rounded-pill daily spending columns (`motion-spec.md` §4, `CHR-2`).
class SpendingDailyBars extends StatefulWidget {
  const SpendingDailyBars({
    super.key,
    required this.points,
    required this.blurred,
    required this.animationCycleKey,
  });

  final List<DailySpendPoint> points;
  final bool blurred;
  final int animationCycleKey;

  @override
  State<SpendingDailyBars> createState() => _SpendingDailyBarsState();
}

class _SpendingDailyBarsState extends State<SpendingDailyBars>
    with SingleTickerProviderStateMixin {
  static const int _barDurationMs = 260;
  static const int _staggerMs = 20;

  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _barDurationMs + 13 * _staggerMs),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      _started = true;
    } else if (!_started) {
      _started = true;
      _controller.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant SpendingDailyBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animationCycleKey != widget.animationCycleKey) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final brand = WallyTheme.brandOf(context);
    final semantic = WallyTheme.semanticOf(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.5;

    var maxPesewas = 0;
    var peakIndex = -1;
    DailySpendPoint? todayPoint;
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      if (p.isToday) todayPoint = p;
      if (p.amountPesewas > maxPesewas) {
        maxPesewas = p.amountPesewas;
        peakIndex = i;
      }
    }

    final highlightedIndex = todayPoint != null
        ? points.indexOf(todayPoint)
        : (maxPesewas > 0 ? peakIndex : -1);

    final summaryPrefix = todayPoint != null ? 'Today' : 'Peak';
    final summaryPesewas = todayPoint?.amountPesewas ?? maxPesewas;
    final formattedValue = widget.blurred
        ? 'GH₵ ••••'
        : Money.formatGhs(summaryPesewas, trimZeroDecimals: true);

    final startLabel = _shortMonthDay(points.first.dayStartUtcMs);
    final endIsToday = points.last.isToday;
    final endLabel = endIsToday
        ? 'Today'
        : _shortMonthDay(points.last.dayStartUtcMs);

    final spokenSummary = widget.blurred
        ? 'Daily spending over ${points.length} days, amounts hidden'
        : 'Daily spending over ${points.length} days, '
              '${summaryPrefix.toLowerCase()} ${spokenCedis(summaryPesewas)}';

    final trackColor = isDark
        ? const Color(0xFF383838)
        : const Color(0xFFEFE9DA);
    final normalFill = isDark
        ? const Color(0xFF5C6964)
        : const Color(0xFFC8C0AF);
    final highlightFill = isDark ? brand.butter : brand.deepGreen;

    final headerLabel = Text(
      'Daily spending',
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
    );
    final headerValue = Text(
      '$summaryPrefix · $formattedValue',
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: brand.primaryFill,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    return Column(
      key: const ValueKey('spending_daily_bars'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stacked) ...[
          headerLabel,
          const SizedBox(height: 2),
          headerValue,
        ] else
          Row(
            children: [
              Expanded(child: headerLabel),
              const SizedBox(width: 8),
              headerValue,
            ],
          ),
        const SizedBox(height: 10),
        Semantics(
          label: spokenSummary,
          child: ExcludeSemantics(
            child: SizedBox(
              height: 48,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return CustomPaint(
                    size: const Size(double.infinity, 48),
                    painter: _DailyBarsPainter(
                      points: points,
                      maxPesewas: maxPesewas,
                      highlightedIndex: highlightedIndex,
                      progress: _controller.value,
                      trackColor: trackColor,
                      normalFill: normalFill,
                      highlightFill: highlightFill,
                      barDurationMs: _barDurationMs,
                      staggerMs: _staggerMs,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              startLabel,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.mutedText,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              endLabel,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: endIsToday ? brand.primaryFill : semantic.mutedText,
                fontWeight: endIsToday ? FontWeight.w600 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _shortMonthDay(int utcMs) {
    final parts = AccraTime.formatShortDate(utcMs).split(' ');
    if (parts.length < 2) return AccraTime.formatShortDate(utcMs);
    return '${parts[0]} ${parts[1]}';
  }
}

class _DailyBarsPainter extends CustomPainter {
  _DailyBarsPainter({
    required this.points,
    required this.maxPesewas,
    required this.highlightedIndex,
    required this.progress,
    required this.trackColor,
    required this.normalFill,
    required this.highlightFill,
    required this.barDurationMs,
    required this.staggerMs,
  });

  final List<DailySpendPoint> points;
  final int maxPesewas;
  final int highlightedIndex;
  final double progress;
  final Color trackColor;
  final Color normalFill;
  final Color highlightFill;
  final int barDurationMs;
  final int staggerMs;

  @override
  void paint(Canvas canvas, Size size) {
    final count = points.length;
    if (count == 0 || size.width <= 0 || size.height <= 0) return;

    final trackPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = trackColor;
    final barPaint = Paint()..style = PaintingStyle.fill;

    final slotWidth = size.width / count;
    final barWidth = math.min(12.0, math.max(4.0, slotWidth * 0.56));
    final radius = Radius.circular(barWidth / 2);
    final totalMs = (barDurationMs + math.max(0, count - 1) * staggerMs)
        .toDouble();

    for (var i = 0; i < count; i++) {
      final centerX = slotWidth * i + slotWidth / 2;
      final left = centerX - barWidth / 2;
      final trackRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 0, barWidth, size.height),
        radius,
      );
      canvas.drawRRect(trackRect, trackPaint);

      final amount = points[i].amountPesewas;
      if (amount <= 0 || maxPesewas <= 0) continue;

      final start = (i * staggerMs) / totalMs;
      final end = (i * staggerMs + barDurationMs) / totalMs;
      final localT = end > start
          ? ((progress - start) / (end - start)).clamp(0.0, 1.0)
          : 1.0;
      final eased = Curves.easeOutCubic.transform(localT);

      // Integer ratio converted to height only at the final paint step.
      final ratio = 0.18 + 0.82 * (amount / maxPesewas);
      final fillHeight = math.max(barWidth, size.height * ratio * eased);
      final fillRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, size.height - fillHeight, barWidth, fillHeight),
        radius,
      );
      barPaint.color = i == highlightedIndex ? highlightFill : normalFill;
      canvas.drawRRect(fillRect, barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DailyBarsPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.maxPesewas != maxPesewas ||
        oldDelegate.highlightedIndex != highlightedIndex ||
        oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.normalFill != normalFill ||
        oldDelegate.highlightFill != highlightFill;
  }
}
