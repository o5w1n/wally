// Amounts stay on one line at the text sizes people really use. Phones step
// through 1.15x and 1.3x before the 1.5x layouts, and that gap split
// "GH₵3,054.85" across two lines.

import 'package:drift/drift.dart' show Value;
import 'package:flutter/rendering.dart';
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

import '../support/fake_sms_bridge.dart';
import '../support/montserrat.dart';

final _amount = RegExp(r'[+−-]?GH₵[\d,]+(\.\d+)?');

void main() {
  setUpAll(loadMontserrat);

  late WallyDatabase db;
  final fixedNow = DateTime.utc(2026, 12, 22, 12);

  Future<void> txn(
    String id, {
    required Direction direction,
    required int amount,
    required String category,
    required String name,
    int fee = 0,
  }) {
    final at = fixedNow.millisecondsSinceEpoch - 3600000;
    return db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: id,
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|$id',
        type: Value(
          direction == Direction.inflow
              ? TransactionType.transferIn
              : TransactionType.transferOut,
        ),
        direction: direction,
        amountPesewas: amount,
        feePesewas: Value(fee),
        counterpartyName: Value(name),
        occurredAt: at,
        categoryId: category,
        source: TxnSource.smsLive,
        createdAt: at,
        updatedAt: at,
      ),
    );
  }

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
    await db.budgetPlanDao.updatePlan(cycleStartDay: 1, budgetPesewas: 1500000);
    await txn(
      'in',
      direction: Direction.inflow,
      amount: 1230545,
      category: DefaultCategoryIds.income,
      name: 'KOFI BOATENG',
    );
    await txn(
      'out',
      direction: Direction.outflow,
      amount: 305485,
      category: DefaultCategoryIds.shopping,
      name: 'GAME STORES GHANA',
      fee: 1075,
    );
  });

  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester, double textScale) async {
    tester.view.physicalSize = const Size(1080, 2340);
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
          clockProvider.overrideWithValue(() => fixedNow),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Every amount on screen that breaks across lines or loses its end.
  List<String> brokenAmounts(WidgetTester tester) {
    final broken = <String>[];
    for (final element in find.byType(RichText).evaluate()) {
      final paragraph = element.renderObject! as RenderParagraph;
      final text = paragraph.text.toPlainText();
      for (final match in _amount.allMatches(text)) {
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: match.start, extentOffset: match.end),
        );
        final lines = boxes.map((b) => b.bottom.round()).toSet();
        // Smaller pesewas sit on the same baseline with a different box.
        final wraps = boxes.any((b) => b.top >= boxes.first.bottom - 1);
        final cut = boxes.any((b) => b.right > paragraph.size.width + 0.5);
        if (lines.isEmpty || wraps || cut) broken.add(match[0]!);
      }
    }
    return broken;
  }

  for (final scale in [1.0, 1.15, 1.3, 1.5, 2.0]) {
    testWidgets(
      'amounts stay whole on Today, Activity and Spending at $scale',
      (tester) async {
        await pumpApp(tester, scale);
        expect(brokenAmounts(tester), isEmpty, reason: 'Today');

        await tester.tap(find.byKey(const ValueKey('nav_activity')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('activity_month_header')),
          findsOneWidget,
        );
        expect(brokenAmounts(tester), isEmpty, reason: 'Activity');

        await tester.tap(find.byKey(const ValueKey('nav_today')));
        await tester.pumpAndSettle();
        final recent = find.byKey(const ValueKey('today_recent_card'));
        await tester.scrollUntilVisible(
          recent,
          200,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .hitTestable()
              .first,
        );
        await tester.pumpAndSettle();
        expect(brokenAmounts(tester), isEmpty, reason: 'Today, scrolled');
        await tester.tap(find.byKey(const ValueKey('nav_spending')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('spending_total')), findsOneWidget);
        expect(brokenAmounts(tester), isEmpty, reason: 'Spending');
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('a name keeps its row when the text is one step up from large', (
    tester,
  ) async {
    // Android's 1.3 step can arrive a hair under 1.3.
    await pumpApp(tester, 1.2999);
    await tester.tap(find.byKey(const ValueKey('nav_activity')));
    await tester.pumpAndSettle();
    final name = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.text('Game Stores Ghana'),
        matching: find.byType(RichText),
      ),
    );
    expect(name.didExceedMaxLines, isFalse);
  });
}
