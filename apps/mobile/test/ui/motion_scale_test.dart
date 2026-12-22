import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/ui/shared/wally_motion_widgets.dart';
import 'package:wally_mobile/ui/shared/wally_segment_track.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';

/// Choreographed pieces keep their own clock; developer screens don't count.
const _exempt = [
  '/debug/',
  '/ledger/',
  'splash_screen',
  'scan_card_stack',
  'wally_mascot',
  'today_wally',
  'theme/wally_theme.dart',
];

Widget _app(Widget child, {bool reduceMotion = false}) => MaterialApp(
  theme: WallyTheme.light(),
  builder: (context, app) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
    child: app!,
  ),
  home: Scaffold(body: child),
);

void main() {
  test('screens take their timings and curves from WallyMotion', () {
    final problems = <String>[];
    for (final file
        in Directory('lib/ui')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
      final path = file.path.replaceAll(r'\', '/');
      if (_exempt.any(path.contains)) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'Duration\(milliseconds: \d|Curves\.|Cubic\(')
            .hasMatch(lines[i])) {
          problems.add('$path:${i + 1} ${lines[i].trim()}');
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  testWidgets('a pushed page arrives in 350 ms and leaves faster', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WallyTheme.light().copyWith(platform: TargetPlatform.android),
        home: const Scaffold(body: Text('first')),
      ),
    );
    final route = MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('second')),
    );
    tester.state<NavigatorState>(find.byType(Navigator)).push(route);
    await tester.pumpAndSettle();
    expect(route.transitionDuration, WallyMotion.slow);
    expect(route.reverseTransitionDuration, WallyMotion.standard);
  });

  testWidgets('a pushed page is there at once when animations are off', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: WallyTheme.light().copyWith(platform: TargetPlatform.android),
        home: const Scaffold(body: Text('first')),
      ),
    );
    final route = MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('second')),
    );
    tester.state<NavigatorState>(find.byType(Navigator)).push(route);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(route.animation!.isCompleted, isTrue);
  });

  testWidgets('a closing block shrinks away instead of vanishing', (
    tester,
  ) async {
    Future<void> show(bool open, {bool reduceMotion = false}) =>
        tester.pumpWidget(
          _app(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WallySizeChange(
                  child: SizedBox(height: open ? 200 : 0, width: 100),
                ),
                const Text('below'),
              ],
            ),
            reduceMotion: reduceMotion,
          ),
        );
    double below() => tester.getTopLeft(find.text('below')).dy;

    await show(true);
    expect(below(), 200);
    await show(false);
    await tester.pump(const Duration(milliseconds: 60));
    expect(below(), inExclusiveRange(0, 200));
    await tester.pumpAndSettle();
    expect(below(), 0);

    await show(true, reduceMotion: true);
    await tester.pumpAndSettle();
    await show(false, reduceMotion: true);
    await tester.pump();
    await tester.pump();
    expect(below(), 0);
  });

  testWidgets('the selected segment fades between options', (tester) async {
    Future<void> show(int selected) => tester.pumpWidget(
      _app(
        WallySegmentTrack<int>(
          segments: const [
            WallySegment(value: 0, label: 'Out', key: ValueKey('out')),
            WallySegment(value: 1, label: 'In', key: ValueKey('in')),
          ],
          selected: selected,
          onChanged: (_) {},
        ),
      ),
    );
    await show(0);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    await show(1);
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });
}
