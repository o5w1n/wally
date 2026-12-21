import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('small pesewas split the figure but keep it exact', (
    tester,
  ) async {
    await _pump(
      tester,
      const WallyMoneyText(
        164050,
        smallPesewas: true,
        style: TextStyle(fontSize: 40),
      ),
    );

    expect(find.text('GH₵1,640.50'), findsOneWidget);
    expect(find.bySemanticsLabel('1,640 cedis 50 pesewas'), findsOneWidget);

    final spans = (tester.widget<Text>(find.byType(Text)).textSpan! as TextSpan)
        .children!
        .cast<TextSpan>();
    expect(spans.map((s) => s.text), ['GH₵1,640', '.50']);
    expect(spans[1].style!.fontSize, lessThan(40));
  });

  testWidgets('small pesewas leave whole and hidden amounts as one run', (
    tester,
  ) async {
    await _pump(
      tester,
      const Column(
        children: [
          WallyMoneyText(10000, smallPesewas: true, trimZeroDecimals: true),
          WallyMoneyText(10000, smallPesewas: true, blurred: true),
        ],
      ),
    );

    expect(find.text('GH₵100'), findsOneWidget);
    expect(find.text('GH₵ ••••'), findsOneWidget);
    for (final text in tester.widgetList<Text>(find.byType(Text))) {
      expect(text.data, isNotNull);
    }
  });
}
