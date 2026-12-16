import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/ui/shared/wally_mascot.dart';

Widget _host(WallyMood mood, {bool reduceMotion = false, String? label}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Center(
        child: WallyMascot(mood: mood, semanticLabel: label),
      ),
    ),
  );
}

void main() {
  testWidgets('exposes one image with the MAS-6 label for every mood', (
    tester,
  ) async {
    for (final mood in WallyMood.values) {
      await tester.pumpWidget(_host(mood));
      expect(
        find.bySemanticsLabel(WallyMascot.defaultLabel(mood)),
        findsOneWidget,
        reason: mood.name,
      );
    }
  });

  testWidgets('caller label wins, e.g. with the sort count', (tester) async {
    await tester.pumpWidget(
      _host(WallyMood.curious, label: 'Wally looks curious: 3 to sort'),
    );
    expect(find.bySemanticsLabel('Wally looks curious: 3 to sort'), findsOne);
  });

  testWidgets('a mood change animates, then stops: nothing loops', (
    tester,
  ) async {
    await tester.pumpWidget(_host(WallyMood.content));
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(_host(WallyMood.celebrating));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pump(const Duration(milliseconds: 1200));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion snaps to the static pose', (tester) async {
    await tester.pumpWidget(_host(WallyMood.content, reduceMotion: true));
    await tester.pumpWidget(_host(WallyMood.hiding, reduceMotion: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);

    await tester.tap(find.byType(WallyMascot));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a tap hops once and settles', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(child: WallyMascot(onTap: () => taps++)),
      ),
    );
    await tester.tap(find.byType(WallyMascot));
    await tester.pump(const Duration(milliseconds: 16));
    expect(taps, 1);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
