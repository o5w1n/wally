import 'package:drift/drift.dart' show Value;
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/ui/shared/transaction_row.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';
import '../support/montserrat.dart';

const _strip = ValueKey('activity_month_strip');
const _reading = ValueKey('activity_day_reading');
const _totals = ValueKey('activity_month_totals');
const _previousDay = ValueKey('activity_previous_day');
const _nextDay = ValueKey('activity_next_day');

void main() {
  setUpAll(loadMontserrat);

  late WallyDatabase db;
  final now = DateTime.utc(2026, 12, 22, 12);

  Future<void> pay(
    String id,
    DateTime at,
    int amount, {
    String category = DefaultCategoryIds.foodMarket,
    String? name = 'AMA MENSAH',
    int fee = 0,
    bool fromCash = false,
  }) {
    final ms = at.millisecondsSinceEpoch;
    return db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: id,
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|$id',
        type: const Value(TransactionType.transferOut),
        direction: Direction.outflow,
        amountPesewas: amount,
        feePesewas: Value(fee),
        drawFromCashPool: Value(fromCash),
        counterpartyName: Value(name),
        occurredAt: ms,
        categoryId: category,
        source: TxnSource.smsLive,
        createdAt: ms,
        updatedAt: ms,
      ),
    );
  }

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
  });

  tearDown(() => db.close());

  Future<void> openActivity(
    WidgetTester tester, {
    double textScale = 1,
    Size size = const Size(1080, 2340),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
    });
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(FakeSmsBridge()),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav_activity')));
    await tester.pumpAndSettle();
  }

  Finder day(int dayOfMonth) =>
      find.byKey(ValueKey('activity_day_${dayOfMonth - 1}'));

  /// Where the middle of a day's bar sits on the strip.
  Offset barOf(WidgetTester tester, int dayOfMonth) {
    final box = tester.getRect(find.byKey(_strip));
    return Offset(box.left + (dayOfMonth - 0.5) * box.width / 31, box.top + 30);
  }

  double listTop(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(const ValueKey('activity_all_list'))).dy;

  Finder reads(String text) =>
      find.descendant(of: find.byKey(_reading), matching: find.text(text));

  testWidgets('picking a day lands on it exactly, even in a long month', (
    tester,
  ) async {
    for (var d = 1; d <= 22; d++) {
      for (var i = 0; i < 6; i++) {
        await pay('d$d-$i', DateTime.utc(2026, 12, d, 8 + i % 4), 1000 + d);
      }
    }
    await openActivity(tester);
    expect(day(1), findsNothing);

    for (final target in [1, 14, 22, 9]) {
      await tester.tapAt(barOf(tester, target));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(day(target)).dy,
        moreOrLessEquals(listTop(tester), epsilon: 0.5),
        reason: '$target December',
      );
    }
    expect(reads('Wed, 9 Dec'), findsOneWidget);
    expect(reads('GH₵60.54'), findsOneWidget);
  });

  testWidgets('a day heading adds a total only when the rows do not say it', (
    tester,
  ) async {
    await pay('one', DateTime.utc(2026, 12, 21, 9), 3000);
    await pay('fee', DateTime.utc(2026, 12, 20, 9), 30000, fee: 300);
    await pay('two-a', DateTime.utc(2026, 12, 19, 9), 1000);
    await pay('two-b', DateTime.utc(2026, 12, 19, 8), 1500);
    await openActivity(tester);
    Finder total(int d, String amount) =>
        find.descendant(of: day(d), matching: find.text(amount));
    expect(total(21, 'GH₵30.00'), findsOneWidget);
    expect(total(20, 'GH₵303.00'), findsOneWidget);
    expect(total(19, 'GH₵25.00'), findsOneWidget);
  });

  testWidgets('dragging moves the list along, and scrolling brings back '
      'the totals', (tester) async {
    for (var d = 1; d <= 22; d++) {
      await pay('d$d', DateTime.utc(2026, 12, d, 9), 1000 * d);
    }
    await openActivity(tester);
    final drag = await tester.startGesture(barOf(tester, 20));
    for (final d in [19, 17, 15, 12]) {
      await drag.moveTo(barOf(tester, d));
      await tester.pump();
    }
    expect(reads('Sat, 12 Dec'), findsOneWidget);
    expect(
      tester.getTopLeft(day(12)).dy,
      moreOrLessEquals(listTop(tester), epsilon: 0.5),
    );
    // Dragging the strip doesn't swipe to another tab.
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.byKey(_strip), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('activity_all_list')),
      const Offset(0, 200),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_reading), findsNothing);
    expect(find.byKey(_totals), findsOneWidget);
  });

  testWidgets('a day with nothing out says so and lands on the one before', (
    tester,
  ) async {
    await pay('a', DateTime.utc(2026, 12, 20, 9), 3000);
    await pay('b', DateTime.utc(2026, 12, 10, 9), 2000);
    await openActivity(tester);
    await tester.tapAt(barOf(tester, 15));
    await tester.pumpAndSettle();
    expect(reads('Tue, 15 Dec'), findsOneWidget);
    expect(reads('Nothing out'), findsOneWidget);
    expect(
      tester.getTopLeft(day(10)).dy,
      moreOrLessEquals(listTop(tester), epsilon: 0.5),
    );

    // Cash was counted when it was withdrawn, but its row is right there.
    await pay('c', DateTime.utc(2026, 12, 12, 9), 1500, fromCash: true);
    await tester.pumpAndSettle();
    await tester.tapAt(barOf(tester, 12));
    await tester.pumpAndSettle();
    expect(reads('Already counted as cash'), findsOneWidget);
  });

  testWidgets(
    'the buttons step a day at a time, up to the last with a figure',
    (tester) async {
      await pay('a', DateTime.utc(2026, 12, 21, 9), 3000);
      await openActivity(tester);
      IconButton button(ValueKey<String> key) =>
          tester.widget<IconButton>(find.byKey(key));

      expect(button(_nextDay).onPressed, isNull);
      await tester.tap(find.byKey(_previousDay));
      await tester.pumpAndSettle();
      expect(reads('Today'), findsOneWidget);
      // No budget, so tomorrow has nothing to say.
      expect(button(_nextDay).onPressed, isNull);

      await tester.tap(find.byKey(_previousDay));
      await tester.pumpAndSettle();
      expect(reads('Yesterday'), findsOneWidget);
      expect(reads('GH₵30.00'), findsOneWidget);

      await db.budgetPlanDao.updatePlan(budgetPesewas: 103000);
      await tester.pumpAndSettle();
      await tester.tapAt(barOf(tester, 31));
      await tester.pumpAndSettle();
      // GH₵1,000 left over the 10 days from the 22nd to the 31st.
      expect(reads('Thu, 31 Dec'), findsOneWidget);
      expect(reads('GH₵100.00'), findsOneWidget);
      expect(reads('to spend'), findsOneWidget);
      expect(button(_nextDay).onPressed, isNull);
    },
  );

  testWidgets('TalkBack hears one adjustable control', (tester) async {
    final handle = tester.ensureSemantics();
    await pay('a', DateTime.utc(2026, 12, 21, 9), 4550);
    await openActivity(tester);
    SemanticsNode node() => tester.getSemantics(
      find
          .descendant(
            of: find.byKey(_strip),
            matching: find.byType(GestureDetector),
          )
          .first,
    );

    expect(node().label, 'Money out, day by day');
    expect(node().value, 'Today, nothing out');
    expect(node().decreasedValue, 'Yesterday, 45 cedis 50 pesewas out');
    tester.semantics.performAction(
      find.semantics.byLabel('Money out, day by day'),
      SemanticsAction.decrease,
    );
    await tester.pumpAndSettle();
    expect(node().value, 'Yesterday, 45 cedis 50 pesewas out');

    await db.appStateDao.setBalanceBlur(true);
    await tester.pumpAndSettle();
    expect(node().value, 'Yesterday, amount hidden');
    expect(reads('GH₵ ••••'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the month title opens the earlier months', (tester) async {
    await pay('dec', DateTime.utc(2026, 12, 21, 9), 3000);
    await pay('oct', DateTime.utc(2026, 10, 3, 9), 7000);
    await openActivity(tester);
    await tester.tap(find.byKey(const ValueKey('activity_month_button')));
    await tester.pumpAndSettle();
    expect(find.text('November'), findsOneWidget);
    // It stops at the first month with a payment.
    expect(find.byKey(const ValueKey('cycle_option_3')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('cycle_option_2')));
    await tester.pumpAndSettle();
    expect(find.text('October'), findsOneWidget);
    expect(find.byKey(const ValueKey('txn_row_oct')), findsOneWidget);
    // A past month starts from its last day.
    await tester.tap(find.byKey(_previousDay));
    await tester.pumpAndSettle();
    expect(reads('Sat, 31 Oct'), findsOneWidget);
  });

  testWidgets('a payday cycle is named by its dates', (tester) async {
    await db.budgetPlanDao.updatePlan(cycleStartDay: 25);
    await pay('a', DateTime.utc(2026, 12, 1, 9), 3000);
    await openActivity(tester);
    expect(find.text('25 Nov - 24 Dec'), findsOneWidget);
  });

  testWidgets('a search after picking a day shows its newest match first', (
    tester,
  ) async {
    await pay('a', DateTime.utc(2026, 12, 20, 9), 3000, name: 'KOFI ADDO');
    await pay('b', DateTime.utc(2026, 12, 10, 9), 2000);
    await openActivity(tester);
    await tester.tapAt(barOf(tester, 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('txn_row_a')).hitTestable(), findsNothing);
    await tester.tap(find.byKey(const ValueKey('activity_search_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('activity_search_field')),
      'kofi',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('txn_row_a')).hitTestable(), findsOne);
    expect(find.byKey(const ValueKey('txn_row_b')), findsNothing);
  });

  testWidgets('picking a day while searching keeps the strip in view', (
    tester,
  ) async {
    await pay('a', DateTime.utc(2026, 12, 20, 9), 3000);
    await pay('b', DateTime.utc(2026, 12, 10, 9), 2000);
    await openActivity(tester);
    await tester.tap(find.byKey(const ValueKey('activity_search_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('activity_search_field')),
      'ama',
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);

    final before = tester.getRect(find.byKey(_strip));
    await tester.tapAt(barOf(tester, 10));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_strip)), before);
    expect(reads('Thu, 10 Dec'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('stepping day by day on a phone on its side stays put', (
    tester,
  ) async {
    for (var d = 1; d <= 22; d++) {
      await pay('d$d', DateTime.utc(2026, 12, d, 9), 1000);
    }
    await openActivity(tester, size: const Size(2340, 1080));
    final back = find.byKey(const ValueKey('activity_previous_day'));
    final before = tester.getRect(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(tester.getRect(back), before);
    expect(reads('Yesterday'), findsOneWidget);
  });

  testWidgets('another month starts from its newest day', (tester) async {
    for (var d = 1; d <= 20; d++) {
      await pay('nov$d', DateTime.utc(2026, 11, d, 9), 1000);
      await pay('dec$d', DateTime.utc(2026, 12, d, 9), 1000);
    }
    await openActivity(tester);
    await tester.tapAt(barOf(tester, 8));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('activity_all_list')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('activity_month_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cycle_option_1')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(day(20)).dy,
      moreOrLessEquals(listTop(tester), epsilon: 0.5),
    );
  });

  for (final (name, size) in [
    ('a small phone', const Size(1080, 1920)),
    ('a phone on its side', const Size(2340, 1080)),
  ]) {
    testWidgets('fits $name at twice the text size', (tester) async {
      for (var d = 1; d <= 22; d++) {
        await pay('d$d', DateTime.utc(2026, 12, d, 9), 1234567);
      }
      await openActivity(tester, textScale: 2, size: size);
      expect(tester.takeException(), isNull);
      // Sideways, the strip starts below the fold and scrolls with the list.
      final sideways = size.width > size.height;
      if (sideways) {
        await tester.drag(
          find.byKey(const ValueKey('activity_all_list')),
          const Offset(0, -90),
        );
        await tester.pumpAndSettle();
      }
      final before = tester.getRect(find.byKey(_strip));
      await tester.tapAt(barOf(tester, 4));
      await tester.pumpAndSettle();
      if (!sideways) {
        expect(tester.getRect(find.byKey(_strip)), before);
      }
      expect(day(4).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('an unsorted payment shows who it went to, not a category', (
    tester,
  ) async {
    const unsorted = DefaultCategoryIds.notSortedYet;
    final at = DateTime.utc(2026, 12, 21, 9);
    await pay(
      'a',
      at,
      3000,
      category: unsorted,
      name: 'KOJO ANTWI-BOASIAKO ENTERPRISE',
    );
    await pay('b', at, 3000, category: unsorted, name: '0244000000');
    await openActivity(tester);
    expect(find.byType(UnsortedDisc), findsNWidgets(2));
    expect(find.text('KA'), findsOneWidget);
    expect(find.byIcon(Icons.question_mark), findsOneWidget);
    expect(find.text('What was it for?'), findsNWidgets(2));
    // The whole name is there, on two lines.
    final name = tester.widget<Text>(
      find.text('Kojo Antwi-boasiako Enterprise'),
    );
    expect(name.maxLines, 2);
  });
}
