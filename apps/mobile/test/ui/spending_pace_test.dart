import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_reminder_bridge.dart';
import '../support/fake_sms_bridge.dart';
import '../support/montserrat.dart';

void main() {
  late WallyDatabase db;
  var now = DateTime.utc(2026, 12, 22, 12);

  setUpAll(loadMontserrat);

  setUp(() async {
    now = DateTime.utc(2026, 12, 22, 12);
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
  });

  tearDown(() => db.close());

  Finder k(String key) => find.byKey(ValueKey(key));
  Finder inside(String key, String text) => find.descendant(
    of: k(key),
    matching: find.textContaining(text, findRichText: true),
  );

  Future<void> pay(
    DateTime at,
    int pesewas, {
    String category = DefaultCategoryIds.foodMarket,
  }) => db.transactionDao.insertTransaction(
    TransactionsCompanion.insert(
      id: '$at',
      provider: 'MTN_MOMO',
      dedupKey: 'MTN_MOMO|$at',
      direction: Direction.outflow,
      amountPesewas: pesewas,
      occurredAt: at.millisecondsSinceEpoch,
      categoryId: category,
      source: TxnSource.smsBackfill,
      createdAt: at.millisecondsSinceEpoch,
      updatedAt: at.millisecondsSinceEpoch,
    ),
  );

  Future<void> openSpending(WidgetTester tester, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(FakeSmsBridge()),
          reminderBridgeProvider.overrideWithValue(FakeReminderBridge()),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      k('today_momo_balance_row'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(k('today_momo_balance_row'));
    await tester.pumpAndSettle();
    await tester.tap(k('today_momo_balance_row'));
    await tester.pumpAndSettle();
  }

  testWidgets('says how far from usual, with both figures under the lines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pay(DateTime.utc(2026, 11, 1), 10000);
    await pay(DateTime.utc(2026, 11, 30), 90000);
    await pay(DateTime.utc(2026, 12, 5), 25050);
    // Part of a day, so it stays out of the comparison.
    await pay(DateTime.utc(2026, 12, 22, 9), 70000);
    await openSpending(tester);

    expect(find.text('GH₵150 more than usual by 21\u00A0Dec'), findsOneWidget);
    expect(inside('spending_pace_so_far', '250.50'), findsOneWidget);
    expect(inside('spending_pace_usual', '100'), findsWidgets);
    expect(find.text('From your last cycle'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        '150 cedis more than usual by 21 Dec. Go to the chart',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('the line under the ring leads to the chart', (tester) async {
    await pay(DateTime.utc(2026, 11, 1), 10000);
    for (final (i, c) in defaultCategorySeeds.take(8).indexed) {
      await pay(DateTime.utc(2026, 12, 5, i), 25050, category: c.id.value);
    }
    await openSpending(tester);
    final usual = inside('spending_pace_usual', 'Usual to 21');
    expect(usual.hitTestable(), findsNothing);
    await tester.tap(k('spending_pace_summary'));
    await tester.pumpAndSettle();
    expect(usual.hitTestable(), findsOneWidget);

    // Coming back through the link on Today starts at the top again.
    await tester.tap(k('nav_today'));
    await tester.pumpAndSettle();
    await tester.tap(k('today_momo_balance_row'));
    await tester.pumpAndSettle();
    expect(k('spending_pace_summary').hitTestable(), findsOneWidget);
    expect(usual.hitTestable(), findsNothing);
  });

  testWidgets('the first day of a cycle says when it starts', (tester) async {
    now = DateTime.utc(2026, 12, 1, 12);
    await pay(DateTime.utc(2026, 11, 1), 10000);
    await pay(DateTime.utc(2026, 12, 1, 9), 25050);
    await openSpending(tester);
    expect(k('spending_pace_summary'), findsNothing);
    expect(k('spending_pace_chart'), findsNothing);
    expect(
      find.text('Starts tomorrow, once the first day is over'),
      findsOneWidget,
    );
  });

  testWidgets('before a full cycle, shows this one and says what is coming', (
    tester,
  ) async {
    await pay(DateTime.utc(2026, 12, 5), 25050);
    await openSpending(tester);
    expect(
      find.text('Your usual appears after one full cycle'),
      findsOneWidget,
    );
    expect(k('spending_pace_so_far'), findsOneWidget);
    expect(k('spending_pace_usual'), findsNothing);
  });

  testWidgets('hidden amounts stay hidden', (tester) async {
    await db.appStateDao.setBalanceBlur(true);
    await pay(DateTime.utc(2026, 11, 1), 10000);
    await pay(DateTime.utc(2026, 12, 5), 25050);
    await openSpending(tester);
    expect(find.text('Spent more than usual by 21\u00A0Dec'), findsOneWidget);
    for (final digits in ['250', '150', '100.']) {
      expect(inside('spending_pace', digits), findsNothing, reason: digits);
    }
  });

  testWidgets('is only for the current cycle', (tester) async {
    await pay(DateTime.utc(2026, 11, 1), 10000);
    await pay(DateTime.utc(2026, 12, 5), 25050);
    await openSpending(tester);
    expect(k('spending_pace'), findsOneWidget);
    await tester.tap(k('spending_month_button'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('November').last);
    await tester.pumpAndSettle();
    expect(k('spending_pace'), findsNothing);
  });

  testWidgets('an empty cycle with nothing to compare shows no chart', (
    tester,
  ) async {
    await openSpending(tester);
    expect(k('spending_empty'), findsOneWidget);
    expect(k('spending_pace'), findsNothing);
  });

  testWidgets('fits at double text size', (tester) async {
    await pay(DateTime.utc(2026, 11, 1), 10000);
    await pay(DateTime.utc(2026, 12, 5), 1234567);
    await openSpending(tester, textScale: 2);
    await tester.ensureVisible(k('spending_pace_usual'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
