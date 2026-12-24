import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/sort_service.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/activity/sort_sheet.dart';
import 'package:wally_mobile/ui/theme/category_colors.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';

void main() {
  late WallyDatabase db;
  late FakeSmsBridge bridge;
  final fixedNow = DateTime.utc(2026, 12, 21, 15, 0);

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    bridge = FakeSmsBridge();
  });

  tearDown(() async {
    await bridge.dispose();
    await db.close();
  });

  Future<Transaction> insertUnsorted({String id = 'txn-sort-1'}) async {
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: id,
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|$id',
        type: const Value(TransactionType.transferOut),
        direction: Direction.outflow,
        amountPesewas: 4500,
        counterpartyName: const Value('KWAME BOATENG'),
        occurredAt: fixedNow.millisecondsSinceEpoch,
        categoryId: DefaultCategoryIds.notSortedYet,
        source: TxnSource.smsLive,
        createdAt: fixedNow.millisecondsSinceEpoch,
        updatedAt: fixedNow.millisecondsSinceEpoch,
      ),
    );
    return (await db.transactionDao.findById(id))!;
  }

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext hostContext;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(bridge),
          clockProvider.overrideWithValue(() => fixedNow),
        ],
        child: MaterialApp(
          theme: WallyTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                hostContext = context;
                return const Text('Host');
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return hostContext;
  }

  testWidgets('one-time notification hint shows only when opened from notification before first notification sort', (tester) async {
    final txn = await insertUnsorted();
    final hostContext = await pumpHost(tester);

    // Not opened from notification -> no hint.
    showSortSheet(hostContext, txn: txn, openedFromNotification: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sort_notification_hint')), findsNothing);
    Navigator.of(hostContext).pop();
    await tester.pumpAndSettle();

    // Opened from notification before first notification sort -> hint shown.
    showSortSheet(hostContext, txn: txn, openedFromNotification: true);
    await tester.pumpAndSettle();
    expect(
      find.text('Next time, tap a category right in the notification'),
      findsOneWidget,
    );
    Navigator.of(hostContext).pop();
    await tester.pumpAndSettle();

    // After notification sort has been used -> hint hidden permanently.
    await db.appStateDao.setNotificationSortUsed(true);
    await tester.pumpAndSettle();
    showSortSheet(hostContext, txn: txn, openedFromNotification: true);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sort_notification_hint')), findsNothing);
  });

  testWidgets('open sort sheet closes automatically when the send is sorted externally', (tester) async {
    final txn = await insertUnsorted();
    final hostContext = await pumpHost(tester);

    showSortSheet(hostContext, txn: txn, openedFromNotification: true);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sort_summary')), findsOneWidget);

    await SortService(db).sort(txn.id, DefaultCategoryIds.foodMarket);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('sort_summary')), findsNothing);
    // Only the sheet closed, not the screen under it.
    expect(find.text('Host'), findsOneWidget);
  });

  testWidgets('a send sorted elsewhere also closes the new category form', (tester) async {
    final txn = await insertUnsorted();
    final hostContext = await pumpHost(tester);
    showSortSheet(hostContext, txn: txn, openedFromNotification: true);
    await tester.pumpAndSettle();
    final newTile = find.byKey(const ValueKey('sort_new_category_tile'));
    await tester.ensureVisible(newTile);
    await tester.tap(newTile);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sort_new_category_sheet')), findsOneWidget);

    await SortService(db).sort(txn.id, DefaultCategoryIds.foodMarket);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sort_new_category_sheet')), findsNothing);
    expect(find.byKey(const ValueKey('sort_summary')), findsNothing);
    expect(find.text('Host'), findsOneWidget);
  });

  testWidgets('new category tile enforces duplicate match with Use existing instead, creates spend category, sorts, and keeps category on undo', (tester) async {
    final txn = await insertUnsorted();
    final hostContext = await pumpHost(tester);

    // pickUnusedCategoryColor picks the first palette colour unused by defaults (#10B981).
    final defaultHexes =
        (await db.categoryDao.listActiveCategories()).map((c) => c.colorHex);
    expect(pickUnusedCategoryColor(defaultHexes), '#10B981');

    showSortSheet(hostContext, txn: txn);
    await tester.pumpAndSettle();

    final newTile = find.byKey(const ValueKey('sort_new_category_tile'));
    await tester.ensureVisible(newTile);
    await tester.tap(newTile);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('sort_new_category_sheet')),
      findsOneWidget,
    );

    final saveButton = find.byKey(const ValueKey('new_category_save_button'));
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);

    // Case + whitespace duplicate offers "Use Food & Market instead".
    await tester.enterText(
      find.byKey(const ValueKey('new_category_name_field')),
      '  food & market  ',
    );
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);
    expect(
      find.byKey(const ValueKey('new_category_use_existing_button')),
      findsOneWidget,
    );
    expect(find.text('Use Food & Market instead'), findsOneWidget);

    // Non-sortable duplicate ("To sort") blocks creation with a muted error.
    await tester.enterText(
      find.byKey(const ValueKey('new_category_name_field')),
      'TO SORT',
    );
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);
    expect(
      find.byKey(const ValueKey('new_category_use_existing_button')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('new_category_duplicate_error')),
      findsOneWidget,
    );

    // Max 24 chars enforced by formatter.
    await tester.enterText(
      find.byKey(const ValueKey('new_category_name_field')),
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
    );
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('new_category_name_field')),
    );
    expect(field.controller?.text.length, 24);

    // Valid new category creates a spend category and sorts the send into it.
    await tester.enterText(
      find.byKey(const ValueKey('new_category_name_field')),
      'Salon',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    // Settling would wait out the five seconds Undo is offered for.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Sorted as Salon'), findsOneWidget);
    expect(find.text('Host'), findsOneWidget);
    final created = (await db.categoryDao.listActiveCategories())
        .singleWhere((c) => c.name == 'Salon');
    expect(created.kind, CategoryKind.spend);
    expect(created.colorHex, '#10B981');
    expect(created.icon, defaultCustomCategoryIcon);
    expect((await db.transactionDao.findById(txn.id))?.categoryId, created.id);
    expect(bridge.cancelledNotifications, contains(txn.id));

    // Undo -> txn reverts, Salon stays.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(
      (await db.transactionDao.findById(txn.id))?.categoryId,
      DefaultCategoryIds.notSortedYet,
    );
    expect(
      (await db.categoryDao.listActiveCategories()).any((c) => c.name == 'Salon'),
      isTrue,
    );
  });

  testWidgets('Use existing instead sorts directly into the matched category', (tester) async {
    final txn = await insertUnsorted();
    final hostContext = await pumpHost(tester);

    showSortSheet(hostContext, txn: txn);
    await tester.pumpAndSettle();

    final newTile = find.byKey(const ValueKey('sort_new_category_tile'));
    await tester.ensureVisible(newTile);
    await tester.tap(newTile);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('new_category_name_field')),
      '  food & market  ',
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('new_category_use_existing_button')),
    );
    // Settling would wait out the five seconds Undo is offered for.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text('Sorted as Food & Market'),
      findsOneWidget,
    );
    expect(
      (await db.transactionDao.findById(txn.id))?.categoryId,
      DefaultCategoryIds.foodMarket,
    );
  });

  testWidgets('sort sheet and new category sheet have zero overflow at 2.0x text scale on 360dp', (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 640 * 2);
    tester.view.devicePixelRatio = 2.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    final txn = await insertUnsorted();
    final hostContext = await pumpHost(tester);

    showSortSheet(hostContext, txn: txn, openedFromNotification: true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final newTile = find.byKey(const ValueKey('sort_new_category_tile'));
    await tester.ensureVisible(newTile);
    await tester.pumpAndSettle();
    await tester.tap(newTile);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
