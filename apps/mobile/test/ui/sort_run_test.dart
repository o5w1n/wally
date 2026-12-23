import 'package:drift/drift.dart' show Value;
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
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';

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
    expect(find.text('4 to sort'), findsOneWidget);

    await tapKey(tester, 'sort_category_transport_fuel');
    // Already saved, so there is nothing left to cancel.
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Done'), findsOneWidget);
    await tapKey(tester, 'sort_just_once_button');
    expect(find.text('3 to sort'), findsOneWidget);
    expect(inSummary('Yaw Boateng'), findsOneWidget);
    expect(find.text('Sorted as Transport & Fuel'), findsOneWidget);
    // A new send starts at the categories, not at the last question.
    expect(k('sort_just_once_button'), findsNothing);

    await tapKey(tester, 'sort_category_transport_fuel');
    await tapKey(tester, 'sort_just_once_button');
    expect(inSummary('Esi Owusu'), findsOneWidget);

    expect(await categoryOf('yaw1'), DefaultCategoryIds.transportFuel);
    expect(await categoryOf('yaw2'), DefaultCategoryIds.transportFuel);
    expect(await categoryOf('esi'), DefaultCategoryIds.notSortedYet);
  });

  testWidgets('Always use clears that person and moves to the next', (
    tester,
  ) async {
    await addSend('yaw1', name: 'YAW BOATENG', minutesAgo: 1);
    await addSend('yaw2', name: 'YAW BOATENG', minutesAgo: 2);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 3);
    await openQueue(tester);

    await tapKey(tester, 'txn_row_yaw1');
    await tapKey(tester, 'sort_category_transport_fuel');
    await tapKey(tester, 'sort_always_use_button');

    expect(inSummary('Ama Serwaa'), findsOneWidget);
    expect(find.text('1 to sort'), findsWidgets);
    expect(await categoryOf('yaw2'), DefaultCategoryIds.transportFuel);
  });

  testWidgets('Undo inside the run goes back to that send', (tester) async {
    await addSend('yaw', name: 'YAW BOATENG', minutesAgo: 1);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 2);
    await openQueue(tester);

    await tapKey(tester, 'txn_row_yaw');
    await tapKey(tester, 'sort_category_transport_fuel');
    await tapKey(tester, 'sort_just_once_button');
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

  testWidgets('closing after a sort still offers Undo for the last one', (
    tester,
  ) async {
    await addSend('yaw', name: 'YAW BOATENG', minutesAgo: 1);
    await addSend('ama', name: 'AMA SERWAA', minutesAgo: 2);
    await openQueue(tester);

    await tapKey(tester, 'txn_row_yaw');
    await tapKey(tester, 'sort_category_transport_fuel');
    await tapKey(tester, 'sort_just_once_button');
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
    await tapKey(tester, 'sort_just_once_button');
    expect(k('sort_run_undo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
