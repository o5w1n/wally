import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/sort_service.dart';
import 'package:wally_mobile/domain/wally_guide.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/activity/sort_payment_card.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';
import '../support/montserrat.dart';

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  late WallyDatabase db;
  final fixedNow = DateTime.utc(2026, 12, 22, 12);

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
  });

  tearDown(() => db.close());

  /// [minutesAgo] orders the queue: smaller is newer.
  Future<void> addSend(
    String id, {
    required String? name,
    required int minutesAgo,
    String? reference,
  }) {
    final at = fixedNow
        .subtract(Duration(minutes: minutesAgo))
        .millisecondsSinceEpoch;
    return db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: id,
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|$id',
        type: const Value(TransactionType.transferOut),
        direction: Direction.outflow,
        amountPesewas: 2550,
        counterpartyName: Value(name),
        reference: Value(reference),
        occurredAt: at,
        categoryId: DefaultCategoryIds.notSortedYet,
        source: TxnSource.smsLive,
        createdAt: at,
        updatedAt: at,
      ),
    );
  }

  Future<String> categoryOf(String id) async =>
      (await db.transactionDao.findById(id))!.categoryId;

  Future<void> openQueue(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411, 900);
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
          smsBridgeProvider.overrideWithValue(FakeSmsBridge()),
          clockProvider.overrideWithValue(() => fixedNow),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(k('today_to_sort_badge'));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(k(key));
    await tester.tap(k(key));
    await tester.pumpAndSettle();
  }

  Finder inSummary(String text) =>
      find.descendant(of: k('sort_summary'), matching: find.text(text));

  testWidgets('the queue and the sheet show what the user typed in MoMo', (
    tester,
  ) async {
    await addSend('a', name: 'YAW BOATENG', minutesAgo: 1, reference: 'Taxi');
    await openQueue(tester);

    expect(find.text('Taxi · today at 11:59'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Yaw Boateng.*reference Taxi')),
      findsOneWidget,
    );

    await tapKey(tester, 'txn_row_a');
    expect(inSummary('“Taxi”'), findsOneWidget);
  });

  testWidgets('a send with no name shows its reference once', (tester) async {
    await addSend('a', name: null, minutesAgo: 1, reference: 'Taxi');
    await openQueue(tester);
    expect(find.text('today at 11:59'), findsOneWidget);
    await tapKey(tester, 'txn_row_a');
    expect(inSummary('Taxi'), findsOneWidget);
    expect(inSummary('“Taxi”'), findsNothing);
  });

  testWidgets('sorting moves on to the same person, then the newest', (
    tester,
  ) async {
    await addSend('esi', name: 'ESI OWUSU', minutesAgo: 1);
    await addSend('yaw1', name: 'YAW BOATENG', minutesAgo: 2);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 3);
    await addSend('yaw2', name: 'YAW BOATENG', minutesAgo: 4);
    await openQueue(tester);

    await tapKey(tester, 'txn_row_yaw1');
    expect(find.text('1 of 4'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    await tapKey(tester, 'sort_category_transport_fuel');
    // Already saved, so there is nothing left to cancel.
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('2 of 4'), findsOneWidget);
    expect(inSummary('Yaw Boateng'), findsOneWidget);
    expect(find.text('Sorted as Transport & Fuel'), findsOneWidget);

    await tapKey(tester, 'sort_category_transport_fuel');
    expect(inSummary('Esi Owusu'), findsOneWidget);

    expect(await categoryOf('yaw1'), DefaultCategoryIds.transportFuel);
    expect(await categoryOf('yaw2'), DefaultCategoryIds.transportFuel);
    expect(await categoryOf('esi'), DefaultCategoryIds.notSortedYet);
  });

  testWidgets('the Always switch clears that person and moves to the next', (
    tester,
  ) async {
    await addSend('yaw1', name: 'YAW BOATENG', minutesAgo: 1);
    await addSend('yaw2', name: 'YAW BOATENG', minutesAgo: 2);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 3);
    await openQueue(tester);

    await tapKey(tester, 'txn_row_yaw1');
    expect(find.text('Would also move 1 past send'), findsOneWidget);
    await tapKey(tester, 'sort_always_switch');
    await tapKey(tester, 'sort_category_transport_fuel');

    expect(inSummary('Ama Serwaa'), findsOneWidget);
    expect(find.text('3 of 3'), findsOneWidget);
    expect(find.text('1 past send moved to Transport & Fuel'), findsOneWidget);
    expect(await categoryOf('yaw2'), DefaultCategoryIds.transportFuel);
    // It was for Yaw, so it's off again for Ama.
    expect(find.text('Always for Ama Serwaa'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(k('sort_always_switch')).value,
      isFalse,
    );

    // One Undo takes back both sends and the rule.
    await tapKey(tester, 'sort_run_undo');
    expect(await categoryOf('yaw1'), DefaultCategoryIds.notSortedYet);
    expect(await categoryOf('yaw2'), DefaultCategoryIds.notSortedYet);
    expect(await db.categoryDao.listActiveRules(), isEmpty);
  });

  testWidgets('Undo inside the run goes back to that send', (tester) async {
    await addSend('yaw', name: 'YAW BOATENG', minutesAgo: 1);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 2);
    await openQueue(tester);

    await tapKey(tester, 'txn_row_yaw');
    await tapKey(tester, 'sort_category_transport_fuel');
    expect(inSummary('Ama Serwaa'), findsOneWidget);

    await tapKey(tester, 'sort_run_undo');
    expect(inSummary('Yaw Boateng'), findsOneWidget);
    expect(k('sort_run_undo'), findsNothing);
    expect(await categoryOf('yaw'), DefaultCategoryIds.notSortedYet);
  });

  testWidgets('Skip leaves a send unsorted and ends after the last one', (
    tester,
  ) async {
    await addSend('yaw', name: 'YAW BOATENG', minutesAgo: 1);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 2);
    await openQueue(tester);

    await tapKey(tester, 'txn_row_yaw');
    await tapKey(tester, 'sort_run_skip');
    expect(inSummary('Ama Serwaa'), findsOneWidget);
    await tapKey(tester, 'sort_run_skip');
    expect(k('sort_summary'), findsNothing);
    expect(await categoryOf('yaw'), DefaultCategoryIds.notSortedYet);
    expect(await categoryOf('ama'), DefaultCategoryIds.notSortedYet);
  });

  testWidgets('the categories stay where they are from send to send', (
    tester,
  ) async {
    // Row heights depend on the real font.
    await tester.runAsync(loadMontserrat);
    await addSend('yaw', name: 'YAW BOATENG', minutesAgo: 1, reference: 'Taxi');
    await addSend('none', name: null, minutesAgo: 2);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 3);
    await openQueue(tester);
    await tapKey(tester, 'txn_row_yaw');
    List<Rect> tiles() => [
      for (final slug in ['food_market', 'transport_fuel', 'shopping'])
        tester.getRect(k('sort_category_$slug')),
    ];
    final before = tiles();
    expect(find.text('Transport'), findsOneWidget);

    await tapKey(tester, 'sort_category_transport_fuel');
    expect(k('sort_always_switch'), findsNothing);
    expect(tiles(), before);
    await tapKey(tester, 'sort_category_shopping');
    expect(inSummary('Ama Serwaa'), findsOneWidget);
    expect(tiles(), before);
  });

  testWidgets('TalkBack hears full category names and which are suggested', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await addSend('yaw', name: 'YAW BOATENG', minutesAgo: 1, reference: 'Taxi');
    await openQueue(tester);
    await tapKey(tester, 'txn_row_yaw');
    final tile = tester.getSemantics(
      find
          .descendant(
            of: k('sort_category_transport_fuel'),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(tile.label, 'Transport & Fuel');
    expect(tile.hint, 'Suggested');
    handle.dispose();
  });

  testWidgets('cards take turns in white, butter and blush', (tester) async {
    for (var i = 0; i < 4; i++) {
      await addSend('s$i', name: 'PERSON $i', minutesAgo: i + 1);
    }
    await openQueue(tester);
    await tapKey(tester, 'txn_row_s0');
    Color? front() {
      final card = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(SortPaymentCard),
              matching: find.byType(Container),
            )
            .first,
      );
      return (card.decoration! as BoxDecoration).color;
    }

    const brand = WallyBrandPalette.light;
    final turns = [brand.raisedSurface, brand.butter, brand.blush];
    for (var i = 0; i < 4; i++) {
      expect(front(), turns[i % 3], reason: 'card $i');
      if (i < 3) await tapKey(tester, 'sort_category_shopping');
    }
    // Undo brings the last card back in the colour it had.
    await tapKey(tester, 'sort_run_undo');
    expect(front(), brand.blush);
  });

  testWidgets('a new category never lands on the send after', (tester) async {
    await addSend('yaw', name: 'YAW BOATENG', minutesAgo: 1);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 2);
    await openQueue(tester);
    await tapKey(tester, 'txn_row_yaw');
    await tapKey(tester, 'sort_new_category_tile');
    await tester.enterText(k('new_category_name_field'), 'Salon');
    // Yaw's send is sorted from its notification meanwhile.
    await SortService(db).sort('yaw', DefaultCategoryIds.foodMarket);
    await tester.pumpAndSettle();
    await tapKey(tester, 'new_category_save_button');

    expect(inSummary('Ama Serwaa'), findsOneWidget);
    expect(await categoryOf('ama'), DefaultCategoryIds.notSortedYet);
    expect(await categoryOf('yaw'), DefaultCategoryIds.foodMarket);
  });

  testWidgets('a double tap sorts one send, not the next one too', (
    tester,
  ) async {
    await addSend('yaw', name: 'YAW BOATENG', minutesAgo: 1);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 2);
    await openQueue(tester);
    await tapKey(tester, 'txn_row_yaw');
    final tile = tester.getCenter(k('sort_category_food_market'));
    await tester.tapAt(tile);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(tile);
    await tester.pumpAndSettle();
    expect(await categoryOf('yaw'), DefaultCategoryIds.foodMarket);
    expect(await categoryOf('ama'), DefaultCategoryIds.notSortedYet);
    expect(inSummary('Ama Serwaa'), findsOneWidget);
  });

  testWidgets('hidden amounts stay hidden on the card', (tester) async {
    await addSend('yaw', name: 'YAW BOATENG', minutesAgo: 1);
    await db.appStateDao.setBalanceBlur(true);
    await openQueue(tester);
    await tapKey(tester, 'txn_row_yaw');
    expect(inSummary('GH₵ ••••'), findsOneWidget);
    expect(find.textContaining('25.50'), findsNothing);
  });

  testWidgets('closing after a sort still offers Undo for the last one', (
    tester,
  ) async {
    await addSend('yaw', name: 'YAW BOATENG', minutesAgo: 1);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 2);
    await openQueue(tester);

    await tapKey(tester, 'txn_row_yaw');
    await tapKey(tester, 'sort_category_transport_fuel');
    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Sorted as Transport & Fuel'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(await categoryOf('yaw'), DefaultCategoryIds.notSortedYet);
  });

  testWidgets('the run fits a small phone at twice the text size', (
    tester,
  ) async {
    await addSend(
      'yaw',
      name: 'YAW BOATENG',
      minutesAgo: 1,
      reference: 'Taxi from the airport to my auntie in Tema and back',
    );
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 2);
    await db.appStateDao.markGuideSeen(WallyGuide.toSort);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openQueue(tester);
    tester.view.physicalSize = const Size(360, 740);
    await tester.pumpAndSettle();

    await tapKey(tester, 'txn_row_yaw');
    await tapKey(tester, 'sort_category_transport_fuel');
    expect(k('sort_run_undo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new category gets the icon the user picked', (tester) async {
    await addSend('a', name: 'YAW BOATENG', minutesAgo: 1);
    await openQueue(tester);
    await tapKey(tester, 'txn_row_a');
    await tapKey(tester, 'sort_new_category_tile');
    await tester.enterText(k('new_category_name_field'), 'Salon');
    await tapKey(tester, 'new_category_icon_content_cut');
    await tapKey(tester, 'new_category_save_button');

    final salon = (await db.categoryDao.listActiveCategories()).singleWhere(
      (c) => c.name == 'Salon',
    );
    expect(salon.icon, 'content_cut');
    expect(await categoryOf('a'), salon.id);
  });

  testWidgets('a category can be deleted while sorting, and brought back', (
    tester,
  ) async {
    await addSend('a', name: 'YAW BOATENG', minutesAgo: 1);
    await openQueue(tester);
    await tapKey(tester, 'txn_row_a');
    await tapKey(tester, 'sort_delete_category_button');

    // Wally's own categories can't go, and a tap on one doesn't sort either.
    await tapKey(tester, 'sort_category_cash');
    expect(k('sort_category_cash'), findsOneWidget);

    await tapKey(tester, 'sort_category_shopping');
    expect(k('sort_category_shopping'), findsNothing);
    expect(find.text('Shopping deleted'), findsOneWidget);
    expect(await categoryOf('a'), DefaultCategoryIds.notSortedYet);

    await tapKey(tester, 'sort_delete_category_undo');
    expect(k('sort_category_shopping'), findsOneWidget);

    await tapKey(tester, 'sort_category_shopping');
    await tapKey(tester, 'sort_delete_category_done');
    await tapKey(tester, 'sort_category_transport_fuel');
    expect(await categoryOf('a'), DefaultCategoryIds.transportFuel);
  });

  testWidgets('closing after a delete still offers Undo', (tester) async {
    await addSend('a', name: 'YAW BOATENG', minutesAgo: 1);
    await openQueue(tester);
    await tapKey(tester, 'txn_row_a');
    await tapKey(tester, 'sort_delete_category_button');
    await tapKey(tester, 'sort_category_shopping');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Shopping deleted'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(
      (await db.categoryDao.listActiveCategories()).map((c) => c.id),
      contains(DefaultCategoryIds.shopping),
    );
  });

  testWidgets('deleting and the icon picker fit a small phone at 200% text', (
    tester,
  ) async {
    await loadMontserrat();
    await addSend('a', name: 'YAW BOATENG', minutesAgo: 1);
    await openQueue(tester);
    await tapKey(tester, 'txn_row_a');
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();

    await tapKey(tester, 'sort_delete_category_button');
    await tapKey(tester, 'sort_category_shopping');
    // The grid was scrolled past it.
    expect(k('sort_delete_category_undo').hitTestable(), findsOneWidget);
    await tapKey(tester, 'sort_delete_category_undo');
    await tapKey(tester, 'sort_delete_category_done');
    await tapKey(tester, 'sort_new_category_tile');
    await tapKey(tester, 'new_category_icon_build');
    await tester.ensureVisible(k('new_category_save_button'));
    // An overflow anywhere above fails the test.
    expect(tester.takeException(), isNull);
  });
}
