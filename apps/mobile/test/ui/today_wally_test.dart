import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/ui/shared/wally_mascot.dart';
import 'package:wally_mobile/ui/today/today_wally.dart';

final _evening = DateTime.utc(2026, 12, 16, 19);
final _morning = DateTime.utc(2026, 12, 16, 9);
final _todayMs = DateTime.utc(2026, 12, 16, 8).millisecondsSinceEpoch;
final _yesterdayMs = DateTime.utc(2026, 12, 15, 20).millisecondsSinceEpoch;

WallyMood _mood({
  bool blur = false,
  bool justCleared = false,
  bool over = false,
  int toSort = 0,
  int? latest,
  DateTime? now,
}) => todayWallyMood(
  blur: blur,
  justCleared: justCleared,
  isOverBudget: over,
  toSortCount: toSort,
  latestOccurredAtMs: latest,
  nowUtc: now ?? _morning,
);

Widget _host({required int toSort, bool blur = false}) => MaterialApp(
  home: Center(
    child: TodayWally(
      blur: blur,
      isOverBudget: false,
      overByPesewas: 0,
      toSortCount: toSort,
      latestOccurredAtMs: _todayMs,
      nowUtc: _morning,
    ),
  ),
);

void main() {
  group('todayWallyMood follows SM-4 priority', () {
    test('hiding the amount beats everything', () {
      expect(
        _mood(blur: true, justCleared: true, over: true, toSort: 3),
        WallyMood.peeking,
      );
    });
    test('celebrating beats over budget', () {
      expect(_mood(justCleared: true, over: true), WallyMood.celebrating);
    });
    test('over budget beats To Sort', () {
      expect(_mood(over: true, toSort: 3), WallyMood.concerned);
    });
    test('To Sort beats sleepy', () {
      expect(_mood(toSort: 2, now: _evening), WallyMood.curious);
    });
    test('sleepy only after 18:00 Accra with nothing spent today', () {
      expect(_mood(latest: _yesterdayMs, now: _evening), WallyMood.sleepy);
      expect(_mood(now: _evening), WallyMood.sleepy);
      expect(_mood(latest: _todayMs, now: _evening), WallyMood.content);
      expect(_mood(latest: _yesterdayMs), WallyMood.content);
    });
  });

  testWidgets('celebrates when To Sort hits zero, then settles', (
    tester,
  ) async {
    await tester.pumpWidget(_host(toSort: 2));
    expect(find.bySemanticsLabel('Wally looks curious: 2 to sort'), findsOne);

    await tester.pumpWidget(_host(toSort: 0));
    expect(find.bySemanticsLabel('Wally celebrates: all sorted'), findsOne);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Wally looks calm'), findsOne);
  });
}
