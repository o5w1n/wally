import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/accra_time.dart';
import '../shared/wally_mascot.dart';
import '../theme/wally_theme.dart';

/// Accra hour (UTC+0, no DST) from which a day with no spending reads sleepy.
const int _sleepyFromHour = 18;

/// How long Wally celebrates clearing To Sort before falling back (MAS-4: < 3 s).
const Duration _celebrateFor = Duration(milliseconds: 2600);

/// SM-4 mood for Today, first match wins.
WallyMood todayWallyMood({
  required bool blur,
  required bool justCleared,
  required bool isOverBudget,
  required int toSortCount,
  required int? latestOccurredAtMs,
  required DateTime nowUtc,
}) {
  if (blur) return WallyMood.hiding;
  if (justCleared) return WallyMood.celebrating;
  if (isOverBudget) return WallyMood.concerned;
  if (toSortCount > 0) return WallyMood.curious;
  final now = nowUtc.toUtc();
  final spentToday =
      latestOccurredAtMs != null &&
      AccraTime.accraDayKey(latestOccurredAtMs) ==
          AccraTime.accraDayKey(now.millisecondsSinceEpoch);
  if (!spentToday && now.hour >= _sleepyFromHour) return WallyMood.sleepy;
  return WallyMood.content;
}

/// Wally in the Today hero. Celebrates once when To Sort drops to zero.
class TodayWally extends StatefulWidget {
  const TodayWally({
    super.key,
    required this.blur,
    required this.isOverBudget,
    required this.overByPesewas,
    required this.toSortCount,
    required this.latestOccurredAtMs,
    required this.nowUtc,
    this.bodyColor,
  });

  final bool blur;
  final bool isOverBudget;
  final int overByPesewas;
  final int toSortCount;
  final int? latestOccurredAtMs;
  final DateTime nowUtc;
  final Color? bodyColor;

  @override
  State<TodayWally> createState() => _TodayWallyState();
}

class _TodayWallyState extends State<TodayWally> {
  bool _justCleared = false;
  Timer? _celebrateTimer;

  @override
  void didUpdateWidget(TodayWally old) {
    super.didUpdateWidget(old);
    if (old.toSortCount > 0 && widget.toSortCount == 0) {
      _celebrateTimer?.cancel();
      _justCleared = true;
      _celebrateTimer = Timer(_celebrateFor, () {
        if (mounted) setState(() => _justCleared = false);
      });
    }
  }

  @override
  void dispose() {
    _celebrateTimer?.cancel();
    super.dispose();
  }

  String _label(WallyMood mood) => switch (mood) {
    WallyMood.celebrating => 'Wally celebrates: all sorted',
    WallyMood.concerned =>
      'Wally looks attentive: over budget by '
          '${spokenCedis(widget.overByPesewas)}',
    WallyMood.curious => 'Wally looks curious: ${widget.toSortCount} to sort',
    _ => WallyMascot.defaultLabel(mood),
  };

  @override
  Widget build(BuildContext context) {
    final mood = todayWallyMood(
      blur: widget.blur,
      justCleared: _justCleared,
      isOverBudget: widget.isOverBudget,
      toSortCount: widget.toSortCount,
      latestOccurredAtMs: widget.latestOccurredAtMs,
      nowUtc: widget.nowUtc,
    );
    return WallyMascot(
      key: const ValueKey('today_wally'),
      mood: mood,
      semanticLabel: _label(mood),
      bodyColor: widget.bodyColor,
    );
  }
}
