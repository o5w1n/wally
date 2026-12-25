import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/ui/shell/wally_dock.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/shared/wally_mascot.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/montserrat.dart';

class _FakeSmsBridge implements SmsBridge {
  String? sharedText;
  String? sharedSubject;

  @override
  Future<bool> checkPermission() async => true;

  @override
  Future<PermissionRequestOutcome> requestPermission() async =>
      PermissionRequestOutcome.granted;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<int> openInboxCursor({
    required List<String> senders,
    int? sinceUtcMs,
  }) async => 0;

  @override
  Future<List<InboxSmsRecord>> nextInboxPage({int pageSize = 200}) async =>
      const [];

  @override
  Future<void> closeInboxCursor() async {}

  @override
  Future<List<PendingSmsRecord>> stagePendingSms() async => const [];

  @override
  Future<void> ackPendingSms() async {}

  @override
  Future<void> scheduleDailyCatchUp() async {}

  @override
  Future<bool> checkNotificationPermission() async => true;

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<bool> openNotificationSettings() async => true;

  @override
  Future<void> postToSortNotification({
    required String txnId,
    required String amountFormatted,
    String? counterpartyName,
    bool hideAmounts = false,
    List<NotificationCategoryOption> suggestions = const [],
  }) async {}

  @override
  Future<void> postSortedConfirmationNotification({
    required String categoryName,
    required NotificationUndoSnapshot undoSnapshot,
  }) async {}

  @override
  Future<void> cancelToSortNotification(String txnId) async {}

  @override
  Future<PendingNotificationAction?> consumePendingNotificationAction() async =>
      null;

  @override
  Future<void> completeNotificationAction({
    required bool success,
    bool databaseChanged = false,
    String? txnId,
  }) async {}

  @override
  Stream<String?> get externalDatabaseChanges => const Stream.empty();

  @override
  Future<String?> consumeInitialSortTxnId() async => null;

  @override
  Future<void> shareText({required String text, String? subject}) async {
    sharedText = text;
    sharedSubject = subject;
  }

  @override
  Future<void> shareFile({
    required String filePath,
    required String mimeType,
    String? subject,
  }) async {}

  @override
  Future<void> clearPendingSmsQueue() async {}

  @override
  Future<bool> canAuthenticateBiometric() async => false;

  @override
  Future<bool> authenticateBiometric({required String reason}) async => false;

  @override
  Future<void> setScreenSecure({required bool secure}) async {}

  @override
  Future<void> completeLiveDrain({required bool success}) async {}
}

void main() {
  late WallyDatabase db;
  late _FakeSmsBridge bridge;
  final fixedNow = DateTime.utc(2026, 12, 22, 12, 0);

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
    bridge = _FakeSmsBridge();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpApp(WidgetTester tester) async {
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
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'To Sort batch rule sorts past sends and Undo reverts the entire batch',
    (tester) async {
      final ts = DateTime.utc(2026, 12, 22, 10, 0).millisecondsSinceEpoch;
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'u1',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|u1',
          type: const Value(TransactionType.transferOut),
          direction: Direction.outflow,
          amountPesewas: 4500,
          counterpartyName: const Value('KWAME BOATENG'),
          occurredAt: ts,
          categoryId: DefaultCategoryIds.notSortedYet,
          source: TxnSource.smsLive,
          createdAt: ts,
          updatedAt: ts,
        ),
      );
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'u2',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|u2',
          type: const Value(TransactionType.transferOut),
          direction: Direction.outflow,
          amountPesewas: 2500,
          counterpartyName: const Value('kwame boateng'),
          occurredAt: ts - 10000,
          categoryId: DefaultCategoryIds.notSortedYet,
          source: TxnSource.smsBackfill,
          createdAt: ts - 10000,
          updatedAt: ts - 10000,
        ),
      );

      await pumpApp(tester);

      // Navigate via Today's To Sort badge straight to Activity -> To Sort tab.
      await tester.tap(find.byKey(const ValueKey('today_to_sort_badge')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('activity_screen')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('txn_row_u1')));
      await tester.pumpAndSettle();

      // The sheet opens on the root navigator, above the dock.
      expect(find.byType(WallyDock).hitTestable(), findsNothing);

      expect(find.text('Would also move 1 past send'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sort_always_switch')));
      await tester.pumpAndSettle();
      expect(find.text('Also moves 1 past send'), findsOneWidget);

      final sortCatFinder = find.byKey(
        const ValueKey('sort_category_food_market'),
      );
      await tester.ensureVisible(sortCatFinder);
      await tester.tap(sortCatFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(const ValueKey('wally_undo_countdown_bar')),
        findsOneWidget,
      );
      expect(find.text('1 past send moved to Food & Market'), findsOneWidget);

      expect(
        find.text('Nothing to sort. Wally will ask when a new send arrives'),
        findsOneWidget,
      );
      expect(
        (await db.transactionDao.findById('u1'))!.categoryId,
        DefaultCategoryIds.foodMarket,
      );
      expect(
        (await db.transactionDao.findById('u2'))!.categoryId,
        DefaultCategoryIds.foodMarket,
      );

      // Undo reverts both transactions and removes the rule.
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(
        (await db.transactionDao.findById('u1'))!.categoryId,
        DefaultCategoryIds.notSortedYet,
      );
      expect(
        (await db.transactionDao.findById('u2'))!.categoryId,
        DefaultCategoryIds.notSortedYet,
      );
      expect(await db.categoryDao.listActiveRules(), isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Unrecognised shows the full message, previews the redacted sample before sharing, and supports dismiss + undo',
    (tester) async {
      await db.rawMessageDao.insertRaw(
        RawMessagesCompanion.insert(
          id: 'raw-unrec-1',
          sender: 'MobileMoney',
          body: 'Payment made to Kwame Mensah 0244123456 for GHS 12.00.',
          bodyHash: 'hash-1',
          receivedAt: fixedNow.millisecondsSinceEpoch,
          parseStatus: ParseStatus.unrecognised,
          parserVersion: 1,
        ),
      );

      await pumpApp(tester);

      await tester.ensureVisible(
        find.byKey(const ValueKey('today_unrecognised_badge')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('today_unrecognised_badge')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('unrecognised_row_raw-unrec-1')),
      );
      await tester.pumpAndSettle();

      // The sheet shows the whole message as received, and why it's here.
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('unrecognised_full_text')))
            .data,
        'Payment made to Kwame Mensah 0244123456 for GHS 12.00.',
      );
      expect(find.textContaining("isn't in your totals"), findsOneWidget);

      // Sharing previews the redacted sample first (CLO-2).
      await tester.tap(
        find.byKey(const ValueKey('share_redacted_start_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('redacted_legend_badge')),
        findsOneWidget,
      );
      expect(find.text('Hidden before sharing'), findsOneWidget);
      expect(
        find.textContaining('Only what you share leaves this phone'),
        findsOneWidget,
      );

      final shareBtn = find.byKey(const ValueKey('share_redacted_button'));
      await tester.ensureVisible(shareBtn);
      await tester.tap(shareBtn);
      await tester.pumpAndSettle();
      expect(bridge.sharedText, isNotNull);
      expect(bridge.sharedText, isNot(contains('Kwame')));
      expect(bridge.sharedText, isNot(contains('0244123456')));

      // Sharing closes the sheet; reopen the message to dismiss it.
      await tester.tap(
        find.byKey(const ValueKey('unrecognised_row_raw-unrec-1')),
      );
      await tester.pumpAndSettle();

      final dismissBtn = find.byKey(
        const ValueKey('dismiss_unrecognised_button'),
      );
      await tester.ensureVisible(dismissBtn);
      await tester.tap(dismissBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        (await db.rawMessageDao.findById('raw-unrec-1'))!.parseStatus,
        ParseStatus.dismissed,
      );

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(
        (await db.rawMessageDao.findById('raw-unrec-1'))!.parseStatus,
        ParseStatus.unrecognised,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'With hide amounts on, an unrecognised message stays covered until Show',
    (tester) async {
      await db.appStateDao.setBalanceBlur(true);
      await db.rawMessageDao.insertRaw(
        RawMessagesCompanion.insert(
          id: 'raw-unrec-2',
          sender: 'MobileMoney',
          body: 'Payment made for GHS 12.00.',
          bodyHash: 'hash-2',
          receivedAt: fixedNow.millisecondsSinceEpoch,
          parseStatus: ParseStatus.unrecognised,
          parserVersion: 1,
        ),
      );

      await pumpApp(tester);
      await tester.ensureVisible(
        find.byKey(const ValueKey('today_unrecognised_badge')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('today_unrecognised_badge')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('unrecognised_row_raw-unrec-2')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('unrecognised_full_text')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('unrecognised_reveal_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('unrecognised_full_text')),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Activity search filters rows and detail sheet edits and soft-deletes with Undo',
    (tester) async {
      final ts = fixedNow.millisecondsSinceEpoch;
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-a',
          provider: 'MANUAL',
          dedupKey: 'manual|t-a',
          direction: Direction.outflow,
          amountPesewas: 3500,
          note: const Value('Waakye lunch'),
          occurredAt: ts,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.quickLog,
          createdAt: ts,
          updatedAt: ts,
        ),
      );
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-b',
          provider: 'MANUAL',
          dedupKey: 'manual|t-b',
          direction: Direction.inflow,
          amountPesewas: 20000,
          note: const Value('Freelance gig'),
          occurredAt: ts - 1000,
          categoryId: DefaultCategoryIds.income,
          source: TxnSource.manual,
          createdAt: ts - 1000,
          updatedAt: ts - 1000,
        ),
      );

      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_activity')));
      await tester.pumpAndSettle();

      // One payment out is already its own total, so the day header adds none.
      final today = find.byKey(const ValueKey('activity_day_21'));
      expect(
        find.descendant(of: today, matching: find.text('Today')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: today, matching: find.text('GH₵35.00')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('activity_search_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('activity_search_field')),
        'Waakye',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('txn_row_t-a')), findsOneWidget);
      expect(find.byKey(const ValueKey('txn_row_t-b')), findsNothing);
      expect(find.text('GH₵35.00'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('txn_row_t-a')));
      await tester.pumpAndSettle();

      final deleteBtn = find.byKey(const ValueKey('detail_delete_button'));
      await tester.ensureVisible(deleteBtn);
      await tester.tap(deleteBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect((await db.transactionDao.findById('t-a'))!.deletedAt, isNotNull);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect((await db.transactionDao.findById('t-a'))!.deletedAt, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Activity Filter sheet applies direction + category, clears filters, and Detail supports 1-tap recategorise with Undo',
    (tester) async {
      final ts = fixedNow.millisecondsSinceEpoch;
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-food',
          provider: 'MANUAL',
          dedupKey: 'manual|t-food',
          direction: Direction.outflow,
          amountPesewas: 3500,
          note: const Value('Waakye'),
          occurredAt: ts,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.quickLog,
          createdAt: ts,
          updatedAt: ts,
        ),
      );
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-in',
          provider: 'MANUAL',
          dedupKey: 'manual|t-in',
          direction: Direction.inflow,
          amountPesewas: 20000,
          note: const Value('Allowance'),
          occurredAt: ts - 1000,
          categoryId: DefaultCategoryIds.income,
          source: TxnSource.manual,
          createdAt: ts - 1000,
          updatedAt: ts - 1000,
        ),
      );

      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_activity')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('activity_filter_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('filter_direction_outflow')));
      await tester.pumpAndSettle();
      final foodFilter = find.byKey(
        const ValueKey('filter_category_food_market'),
      );
      await tester.ensureVisible(foodFilter);
      await tester.tap(foodFilter);
      await tester.pumpAndSettle();

      final applyBtn = find.byKey(
        const ValueKey('activity_filter_apply_button'),
      );
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(find.text('Filter · 2'), findsOneWidget);
      expect(find.byKey(const ValueKey('txn_row_t-food')), findsOneWidget);
      expect(find.byKey(const ValueKey('txn_row_t-in')), findsNothing);

      // Clear active filters from the inline bar.
      await tester.tap(
        find.byKey(const ValueKey('activity_active_clear_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('txn_row_t-in')), findsOneWidget);

      // 1-tap recategorise from TransactionDetailSheet + Undo.
      await tester.tap(find.byKey(const ValueKey('txn_row_t-food')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detail_category_row')));
      await tester.pumpAndSettle();

      final transportPick = find.byKey(
        const ValueKey('detail_pick_category_transport_fuel'),
      );
      await tester.ensureVisible(transportPick);
      await tester.tap(transportPick);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(const ValueKey('wally_undo_countdown_bar')),
        findsOneWidget,
      );

      expect(find.text('Moved to Transport & Fuel'), findsOneWidget);
      expect(
        (await db.transactionDao.findById('t-food'))!.categoryId,
        DefaultCategoryIds.transportFuel,
      );

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(
        (await db.transactionDao.findById('t-food'))!.categoryId,
        DefaultCategoryIds.foodMarket,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Today cycle strip opens Spending by category with cycle switching and drill-down to filtered Activity',
    (tester) async {
      final decTs = DateTime.utc(2026, 12, 22, 10).millisecondsSinceEpoch;
      final novTs = DateTime.utc(2026, 11, 15, 10).millisecondsSinceEpoch;
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-dec-food',
          provider: 'MANUAL',
          dedupKey: 'manual|t-dec-food',
          direction: Direction.outflow,
          amountPesewas: 7500,
          note: const Value('Lunch'),
          occurredAt: decTs,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.manual,
          createdAt: decTs,
          updatedAt: decTs,
        ),
      );
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-dec-transport',
          provider: 'MANUAL',
          dedupKey: 'manual|t-dec-transport',
          direction: Direction.outflow,
          amountPesewas: 2500,
          note: const Value('Trotro'),
          occurredAt: decTs - 1000,
          categoryId: DefaultCategoryIds.transportFuel,
          source: TxnSource.manual,
          createdAt: decTs - 1000,
          updatedAt: decTs - 1000,
        ),
      );
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-nov-bills',
          provider: 'MANUAL',
          dedupKey: 'manual|t-nov-bills',
          direction: Direction.outflow,
          amountPesewas: 5000,
          note: const Value('ECG'),
          occurredAt: novTs,
          categoryId: DefaultCategoryIds.utilitiesBills,
          source: TxnSource.manual,
          createdAt: novTs,
          updatedAt: novTs,
        ),
      );

      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('today_momo_balance_row')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('spending_by_category_screen')),
        findsOneWidget,
      );
      expect(find.text('December'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);

      // Switch to previous cycle (Nov 2026).
      Future<void> pickCycle(int option) async {
        await tester.tap(find.byKey(const ValueKey('spending_month_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('cycle_option_$option')));
        await tester.pumpAndSettle();
      }

      await pickCycle(1);
      expect(find.text('November'), findsOneWidget);
      expect(find.text('GH₵50.00'), findsWidgets);
      expect(find.text('100%'), findsOneWidget);

      // Switch back to Dec 2026, select Food & Market on 1st tap, then drill
      // down into Activity on 2nd tap (Wave 3 slice/row select -> drill-down).
      await pickCycle(0);
      final foodRow = find.byKey(
        const ValueKey('spending_row_${DefaultCategoryIds.foodMarket}'),
      );
      await tester.ensureVisible(foodRow);
      await tester.pumpAndSettle();
      await tester.tap(foodRow);
      await tester.pumpAndSettle();
      expect(find.text('75% · Tap to open'), findsOneWidget);
      await tester.tap(foodRow);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('activity_screen')), findsOneWidget);
      expect(find.text('Filter · 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('txn_row_t-dec-food')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('txn_row_t-dec-transport')),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Activity paper header, month title, and standalone Wally empty states',
    (tester) async {
      final novTs = DateTime.utc(2026, 11, 15, 10).millisecondsSinceEpoch;
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-nov-only',
          provider: 'MANUAL',
          dedupKey: 'manual|t-nov-only',
          direction: Direction.outflow,
          amountPesewas: 4000,
          note: const Value('November trotro'),
          occurredAt: novTs,
          categoryId: DefaultCategoryIds.transportFuel,
          source: TxnSource.manual,
          createdAt: novTs,
          updatedAt: novTs,
        ),
      );

      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_activity')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('activity_header_band')),
        findsOneWidget,
      );
      expect(find.text('December'), findsOneWidget);
      // An empty month has no strip to pick from.
      expect(find.byKey(const ValueKey('activity_month_strip')), findsNothing);
      expect(find.text('No transactions in this cycle'), findsOneWidget);
      expect(
        tester
            .widget<WallyMascot>(
              find.byKey(const ValueKey('activity_empty_wally')),
            )
            .mood,
        WallyMood.content,
      );

      // Switch to previous cycle (November) -> sees November transaction.
      await tester.tap(find.byKey(const ValueKey('activity_month_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cycle_option_1')));
      await tester.pumpAndSettle();
      expect(find.text('November'), findsOneWidget);
      expect(find.byKey(const ValueKey('txn_row_t-nov-only')), findsOneWidget);

      // Empty To Sort shows standalone Wally celebrating.
      await tester.tap(find.text('To sort'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<WallyMascot>(
              find.byKey(const ValueKey('to_sort_empty_wally')),
            )
            .mood,
        WallyMood.celebrating,
      );

      // Empty Unrecognised shows standalone Wally content.
      await tester.tap(find.text('Unrecognised'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<WallyMascot>(
              find.byKey(const ValueKey('unrecognised_empty_wally')),
            )
            .mood,
        WallyMood.content,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Activity renders brand new empty state and reduced-motion rows cleanly',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('nav_activity')));
      await tester.pumpAndSettle();

      expect(find.text('No transactions yet'), findsOneWidget);
      expect(find.text('Quick-log spending'), findsOneWidget);

      final decTs = DateTime.utc(2026, 12, 22, 10).millisecondsSinceEpoch;
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-rm-1',
          provider: 'MANUAL',
          dedupKey: 'manual|t-rm-1',
          direction: Direction.outflow,
          amountPesewas: 2500,
          note: const Value('Kenkey'),
          occurredAt: decTs,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.manual,
          createdAt: decTs,
          updatedAt: decTs,
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const ValueKey('txn_row_t-rm-1')), findsOneWidget);
    },
  );

  testWidgets('Suggested categories share one height', (tester) async {
    // Which names wrap depends on the real font's width.
    await tester.runAsync(loadMontserrat);
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final ts = DateTime.utc(2026, 12, 22, 10).millisecondsSinceEpoch;
    Future<void> send(String id, String category, {bool edited = false}) =>
        db.transactionDao.insertTransaction(
          TransactionsCompanion.insert(
            id: id,
            provider: 'MTN_MOMO',
            dedupKey: 'MTN_MOMO|$id',
            type: const Value(TransactionType.transferOut),
            direction: Direction.outflow,
            amountPesewas: 4500,
            counterpartyName: const Value('KWAME BOATENG'),
            reference: const Value('trotro'),
            occurredAt: ts,
            categoryId: category,
            userEdited: Value(edited),
            source: TxnSource.smsLive,
            createdAt: ts,
            updatedAt: ts,
          ),
        );
    // Shopping fits one line; the reference brings in Transport & Fuel,
    // which needs two.
    await send('past', DefaultCategoryIds.shopping, edited: true);
    await send('new', DefaultCategoryIds.notSortedYet);

    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('today_to_sort_badge')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('txn_row_new')));
    await tester.pumpAndSettle();

    final tints = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.hint == 'Suggested',
    );
    expect(tints, findsAtLeastNWidgets(2));
    final heights = {for (final e in tints.evaluate()) e.size!.height.round()};
    expect(heights, hasLength(1));
  });
}
