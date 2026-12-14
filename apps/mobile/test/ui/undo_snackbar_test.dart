import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/domain/sort_service.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';

void main() {
  Future<void> showUndo(
    WidgetTester tester, {
    bool reduceMotion = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showWallyUndoSnackBar(
                context,
                message: 'Sorted',
                onUndo: () async => UndoResult.applied,
              ),
              child: const Text('Act'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Act'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('F-2 the Undo snackbar closes when its window ends (REV-1)', (
    tester,
  ) async {
    await showUndo(tester);
    expect(find.text('Sorted'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('wally_undo_countdown_bar')),
      findsOneWidget,
    );

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets(
    'F-2 under reduced motion there is no frozen bar, and it still closes',
    (tester) async {
      await showUndo(tester, reduceMotion: true);
      expect(find.text('Sorted'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('wally_undo_countdown_bar')),
        findsNothing,
      );

      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    },
  );
}
