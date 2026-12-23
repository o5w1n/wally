import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/settings/budget_editor_sheet.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';

import '../support/montserrat.dart';

void main() {
  setUpAll(loadMontserrat);

  late WallyDatabase db;
  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.budgetPlanDao.updatePlan(budgetPesewas: 100000);
  });
  tearDown(() => db.close());

  Finder k(String key) => find.byKey(ValueKey(key));

  Future<void> open(WidgetTester tester, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 22, 12)),
        ],
        child: MaterialApp(
          theme: WallyTheme.light(),
          home: Consumer(
            builder: (context, ref, _) {
              ref.watch(budgetPlanStreamProvider);
              return Scaffold(
                body: TextButton(
                  onPressed: () => showBudgetEditorSheet(context),
                  child: const Text('open'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the start day is picked on a calendar and saved', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('1st'), findsOneWidget);
    expect(find.text('Next reset: 1 Jan'), findsOneWidget);

    await tester.tap(k('budget_editor_cycle_day_field'));
    await tester.pumpAndSettle();
    // Seven to a row, like a calendar, and only days every month has.
    expect(
      tester.getTopLeft(k('cycle_day_1')).dy,
      tester.getTopLeft(k('cycle_day_7')).dy,
    );
    expect(
      tester.getTopLeft(k('cycle_day_8')).dx,
      tester.getTopLeft(k('cycle_day_1')).dx,
    );
    expect(k('cycle_day_28'), findsOneWidget);
    expect(k('cycle_day_29'), findsNothing);

    final handle = tester.ensureSemantics();
    expect(
      tester.getSemantics(k('cycle_day_1')),
      isSemantics(
        label: '1st',
        isButton: true,
        isSelected: true,
        isInMutuallyExclusiveGroup: true,
        hasTapAction: true,
      ),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();

    await tester.tap(k('cycle_day_25'));
    await tester.pumpAndSettle();
    expect(k('cycle_day_25'), findsNothing);
    expect(find.text('25th'), findsOneWidget);
    expect(find.text('Next reset: 25 Dec'), findsOneWidget);

    await tester.tap(k('budget_editor_save_button'));
    await tester.pumpAndSettle();
    expect((await db.budgetPlanDao.getPlan()).cycleStartDay, 25);
  });

  testWidgets('closing the calendar keeps the day, and it fits 2x text', (
    tester,
  ) async {
    await open(tester, textScale: 2);
    await tester.ensureVisible(k('budget_editor_cycle_day_field'));
    await tester.tap(k('budget_editor_cycle_day_field'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(find.text('1st'), findsOneWidget);
  });
}
