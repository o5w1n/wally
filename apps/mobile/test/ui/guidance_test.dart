import 'package:drift/drift.dart' show Value;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/wally_guide.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/shell/wally_dock.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';
import '../support/montserrat.dart';

class _DeniedSmsBridge extends FakeSmsBridge {
  @override
  Future<bool> checkPermission() async => false;
}

void main() {
  setUpAll(loadMontserrat);

  late WallyDatabase db;
  final now = DateTime.utc(2026, 12, 21, 12);

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
  });
  tearDown(() => db.close());

  Future<void> addSend({
    String category = DefaultCategoryIds.notSortedYet,
    bool edited = false,
    TxnSource source = TxnSource.smsLive,
  }) => db.transactionDao.insertTransaction(
    TransactionsCompanion.insert(
      id: 'send-$category-${source.name}',
      provider: 'MTN_MOMO',
      dedupKey: 'send-$category-${source.name}',
      type: const Value(TransactionType.transferOut),
      direction: Direction.outflow,
      amountPesewas: 4500,
      counterpartyName: const Value('ESI OWUSU'),
      occurredAt: now.millisecondsSinceEpoch - 1000,
      categoryId: category,
      source: source,
      userEdited: Value(edited),
      createdAt: 0,
      updatedAt: 0,
    ),
  );

  Future<void> pumpApp(WidgetTester tester, {FakeSmsBridge? bridge}) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(bridge ?? FakeSmsBridge()),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder k(String key) => find.byKey(ValueKey(key));
  Finder tab(String name) =>
      find.descendant(of: find.byType(WallyDock), matching: find.text(name));
  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('Get started leaves out what the hero already offers', (
    tester,
  ) async {
    await addSend();
    await pumpApp(tester);

    expect(k('get_started_card'), findsOneWidget);
    expect(k('get_started_capture'), findsNothing);
    expect(k('hint_safeToSpend'), findsNothing);
    // The hero's own buttons carry these two, so the card doesn't repeat them.
    expect(k('today_set_budget_button'), findsOneWidget);
    expect(k('today_to_sort_badge'), findsOneWidget);
    double labelSize(String text) => tester
        .renderObject<RenderParagraph>(find.text(text))
        .text
        .style!
        .fontSize!;
    expect(labelSize('1 to sort'), labelSize('Set a monthly budget'));
    expect(k('get_started_budget'), findsNothing);
    expect(k('get_started_sort'), findsNothing);
    expect(find.text('Set a monthly budget'), findsOneWidget);

    await tap(tester, k('get_started_log'));
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tap(tester, k('today_to_sort_badge'));
    expect(k('hint_toSort'), findsOneWidget);
    await tap(tester, k('hint_toSort_dismiss'));
    expect(k('hint_toSort'), findsNothing);

    await tap(tester, tab('Today'));
    await tap(tester, k('get_started_dismiss'));
    expect(k('get_started_card'), findsNothing);
    expect(parseGuidesSeen((await db.appStateDao.getState()).guidesSeen), {
      WallyGuide.toSort,
      WallyGuide.getStarted,
    });
  });

  testWidgets('A budget explains Safe-to-Spend first, then the steps left', (
    tester,
  ) async {
    await db.budgetPlanDao.updatePlan(budgetPesewas: 100000);
    await pumpApp(tester);

    expect(k('hint_safeToSpend'), findsOneWidget);
    expect(k('get_started_card'), findsNothing);
    await tap(tester, k('hint_safeToSpend_dismiss'));
    expect(k('hint_safeToSpend'), findsNothing);
    expect(k('get_started_card'), findsOneWidget);
    expect(
      tester.getSemantics(k('get_started_budget')).label,
      'Set a monthly budget, done',
    );
    expect(k('get_started_sort'), findsNothing);
  });

  testWidgets('Get started leaves for good once every step is done', (
    tester,
  ) async {
    await db.budgetPlanDao.updatePlan(budgetPesewas: 100000);
    await db.appStateDao.markGuideSeen(WallyGuide.safeToSpend);
    await addSend(category: DefaultCategoryIds.foodMarket, edited: true);
    await addSend(
      category: DefaultCategoryIds.shopping,
      source: TxnSource.quickLog,
    );
    await pumpApp(tester);

    expect(k('get_started_card'), findsNothing);
    expect(
      parseGuidesSeen((await db.appStateDao.getState()).guidesSeen),
      contains(WallyGuide.getStarted),
    );
  });

  testWidgets('Without MoMo alerts, Today still says how to start', (
    tester,
  ) async {
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.denied);
    await pumpApp(tester, bridge: _DeniedSmsBridge());

    expect(find.textContaining('works without MoMo alerts'), findsOneWidget);
    expect(k('today_permission_banner'), findsOneWidget);
    expect(k('get_started_capture'), findsNothing);
    expect(
      find.text('No activity yet. Tap + to log what you spend'),
      findsOneWidget,
    );
  });

  testWidgets('How Wally works explains the limits and brings tips back', (
    tester,
  ) async {
    await db.appStateDao.markGuideSeen(WallyGuide.getStarted);
    await pumpApp(tester);
    expect(k('get_started_card'), findsNothing);

    await tap(tester, tab('Settings'));
    await tap(tester, k('settings_how_wally_works_tile'));
    expect(find.textContaining('Telecel'), findsNothing);
    await tap(tester, find.text('Reads MTN MoMo alerts only'));
    expect(find.textContaining('Telecel'), findsOneWidget);

    await tap(tester, k('show_tips_again_button'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, tab('Today'));
    expect(k('get_started_card'), findsOneWidget);
  });

  testWidgets('Guides fit a small phone at 2x text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await addSend();
    await pumpApp(tester);
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await db.budgetPlanDao.updatePlan(budgetPesewas: 100000);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
