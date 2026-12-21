import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/ui/shared/wally_sheet.dart';

void main() {
  // Resolves the style the way Flutter does for the real status bar: the
  // topmost annotation at the centre of the status-bar strip.
  SystemUiOverlayStyle? statusBarStyle(WidgetTester tester) {
    final view = tester.view;
    final layer = tester.binding.renderViews.first.debugLayer!;
    return layer.find<SystemUiOverlayStyle>(
      Offset(view.physicalSize.width / 2, view.padding.top / 2),
    );
  }

  testWidgets('an open sheet turns the status-bar icons light over a light '
      'page', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 72);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark,
          child: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showWallySheet<void>(
                    context: context,
                    builder: (_) =>
                        const SizedBox(height: 200, child: Text('Sheet')),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(statusBarStyle(tester)?.statusBarIconBrightness, Brightness.dark);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(statusBarStyle(tester)?.statusBarIconBrightness, Brightness.light);

    await tester.tapAt(const Offset(20, 100));
    await tester.pumpAndSettle();
    expect(find.text('Sheet'), findsNothing);
    expect(statusBarStyle(tester)?.statusBarIconBrightness, Brightness.dark);
  });
}
