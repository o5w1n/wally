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
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_parser/wally_parser.dart';

class _FakeSmsBridge implements SmsBridge {
  bool permissionGranted = true;
  String? initialSortTxnId;
  int requestPermissionCalls = 0;
  bool denyRequests = false;

  @override
  Future<bool> checkPermission() async => permissionGranted;

  @override
  Future<PermissionRequestOutcome> requestPermission() async {
    requestPermissionCalls++;
    if (denyRequests) return PermissionRequestOutcome.denied;
    permissionGranted = true;
    return PermissionRequestOutcome.granted;
  }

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
  Future<void> postToSortNotification({
    required String txnId,
    required String amountFormatted,
    String? counterpartyName,
  }) async {}

  @override
  Future<String?> consumeInitialSortTxnId() async {
    final id = initialSortTxnId;
    initialSortTxnId = null;
    return id;
  }

  @override
  Future<void> shareText({required String text, String? subject}) async {}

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
    'Today shows summary-only without budget, sets budget via sheet, hides zero badges, and toggles blur',
    (tester) async {
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-in',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|in1',
          type: const Value(TransactionType.transferIn),
          direction: Direction.inflow,
          amountPesewas: 150000,
          balanceAfterPesewas: const Value(250000),
          counterpartyName: const Value('AMA MENSAH'),
          occurredAt: DateTime.utc(2026, 12, 22, 9, 0).millisecondsSinceEpoch,
          categoryId: DefaultCategoryIds.income,
          source: TxnSource.smsBackfill,
          createdAt: DateTime.utc(2026, 12, 22, 9, 0).millisecondsSinceEpoch,
          updatedAt: DateTime.utc(2026, 12, 22, 9, 0).millisecondsSinceEpoch,
        ),
      );

      await pumpApp(tester);

      expect(find.byKey(const ValueKey('today_screen')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('today_summary_hero_card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('today_momo_balance_card')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('today_cycle_strip')), findsOneWidget);
      expect(find.byKey(const ValueKey('today_cash_pool_row')), findsNothing);
      expect(find.text('Fees'), findsOneWidget);
      expect(find.byKey(const ValueKey('today_to_sort_badge')), findsNothing);
      expect(
        find.byKey(const ValueKey('today_unrecognised_badge')),
        findsNothing,
      );
      expect(find.text('GH₵2,500.00'), findsOneWidget);
      expect(find.textContaining('as of today at 09:00'), findsOneWidget);

      // Set a monthly budget of GH₵1,000.00 -> 10 days left -> GH₵100/day.
      await tester.tap(find.byKey(const ValueKey('today_set_budget_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('budget_editor_amount_field')),
        '1000',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('budget_editor_save_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('today_safe_to_spend_card')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('today_cycle_strip')), findsOneWidget);
      expect(find.text('GH₵100'), findsOneWidget);
      expect(find.text('10 days left'), findsOneWidget);
      expect(find.text('GH₵2,500.00'), findsOneWidget);
      expect(find.textContaining('as of today at 09:00'), findsOneWidget);

      // Toggle balance blur -> masks amounts.
      await tester.tap(find.byKey(const ValueKey('today_balance_blur_button')));
      await tester.pumpAndSettle();
      expect(find.text('GH₵ ••••'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Today shows calm over-budget copy, actionable badges, and opens SortSheet from notification txnId',
    (tester) async {
      await db.budgetPlanDao.updatePlan(budgetPesewas: 5000);
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-sort-1',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|s1',
          type: const Value(TransactionType.transferOut),
          direction: Direction.outflow,
          amountPesewas: 8000,
          feePesewas: const Value(75),
          counterpartyName: const Value('KWAME BOATENG'),
          occurredAt: DateTime.utc(2026, 12, 22, 10, 0).millisecondsSinceEpoch,
          categoryId: DefaultCategoryIds.notSortedYet,
          source: TxnSource.smsLive,
          createdAt: DateTime.utc(2026, 12, 22, 10, 0).millisecondsSinceEpoch,
          updatedAt: DateTime.utc(2026, 12, 22, 10, 0).millisecondsSinceEpoch,
        ),
      );
      bridge.initialSortTxnId = 't-sort-1';

      await pumpApp(tester);

      // Notification tap opened SortSheet automatically for t-sort-1.
      expect(find.text('To Sort'), findsOneWidget);
      expect(find.text('KWAME BOATENG'), findsWidgets);

      // Close SortSheet and inspect Today screen badges & over-budget copy.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(
        find.text('Over budget by GH₵30.75 · GH₵0.75 in fees this cycle'),
        findsOneWidget,
      );
      expect(find.text('1 To Sort'), findsOneWidget);

      // Tapping "+" opens Quick-log without switching active tab.
      await tester.tap(find.byKey(const ValueKey('nav_quick_log')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('quick_log_text_field')),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('today_screen')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Today shows Cash on hand row when cash pool > 0 and compact capture-off bar when denied',
    (tester) async {
      bridge.permissionGranted = false;
      await db.appStateDao.setSmsPermissionState(SmsPermissionState.denied);
      await db.budgetPlanDao.updatePlan(budgetPesewas: 150000);
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-cash-1',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|cash1',
          type: const Value(TransactionType.cashOut),
          direction: Direction.outflow,
          amountPesewas: 20000,
          feePesewas: const Value(200),
          balanceAfterPesewas: const Value(85000),
          counterpartyName: const Value('AGENT KOJO'),
          occurredAt: DateTime.utc(2026, 12, 22, 8, 0).millisecondsSinceEpoch,
          categoryId: DefaultCategoryIds.cash,
          source: TxnSource.smsBackfill,
          createdAt: DateTime.utc(2026, 12, 22, 8, 0).millisecondsSinceEpoch,
          updatedAt: DateTime.utc(2026, 12, 22, 8, 0).millisecondsSinceEpoch,
        ),
      );

      await pumpApp(tester);

      expect(
        find.byKey(const ValueKey('today_permission_banner')),
        findsOneWidget,
      );
      expect(find.text('MoMo capture is off · Turn on'), findsOneWidget);
      expect(find.byKey(const ValueKey('today_cash_pool_row')), findsOneWidget);
      expect(find.text('Cash on hand'), findsOneWidget);
      expect(find.text('GH₵200.00'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('today_permission_banner')));
      await tester.pumpAndSettle();

      // The banner explains first; Android is asked only from the sheet.
      expect(bridge.requestPermissionCalls, 0);
      expect(
        find.byKey(const ValueKey('enable_capture_sheet')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('enable_capture_allow_button')),
      );
      await tester.pumpAndSettle();

      expect(bridge.requestPermissionCalls, 1);
      expect(find.byKey(const ValueKey('enable_capture_sheet')), findsNothing);
      expect(
        find.text('Capture is on. Reading your MoMo messages'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('today_permission_banner')),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  Future<void> insertOutflow({
    required String id,
    required int amountPesewas,
    String? note,
  }) {
    final at = DateTime.utc(2026, 12, 22, 9, 0).millisecondsSinceEpoch;
    return db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: id,
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|$id',
        type: const Value(TransactionType.billPayment),
        direction: Direction.outflow,
        amountPesewas: amountPesewas,
        counterpartyName: const Value('KOFI STORES'),
        note: Value(note),
        occurredAt: at,
        categoryId: DefaultCategoryIds.foodMarket,
        source: TxnSource.smsBackfill,
        createdAt: at,
        updatedAt: at,
      ),
    );
  }

  testWidgets(
    'F-1 Today shows a skeleton, never "No transactions yet", while loading',
    (tester) async {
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
            // A first load that never completes.
            transactionsStreamProvider.overrideWith(
              (ref) => const Stream<List<TransactionWithCategory>>.empty()
                  .asBroadcastStream()
                  .where((_) => false),
            ),
          ],
          child: const WallyApp(),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.byKey(const ValueKey('today_screen')), findsOneWidget);
      expect(find.byKey(const ValueKey('wally_list_skeleton')), findsOneWidget);
      expect(find.textContaining('No transactions yet'), findsNothing);
    },
  );

  testWidgets(
    'F-4 hiding amounts swaps the hero instantly, with no crossfade',
    (tester) async {
      await db.budgetPlanDao.updatePlan(budgetPesewas: 100000);
      await pumpApp(tester);
      expect(find.text('GH₵100'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('today_balance_blur_button')));
      await tester.pump();
      await tester.pump();

      // One frame later the real figure must already be gone.
      expect(find.text('GH₵100'), findsNothing);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'F-3 Cancel in edit mode reverts, and Close asks before discarding',
    (tester) async {
      await insertOutflow(id: 't-edit', amountPesewas: 5000);
      await pumpApp(tester);

      await tester.tap(find.text('KOFI STORES'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detail_edit_toggle_button')));
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Done'), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('detail_amount_field')),
        '75.00',
      );
      await tester.tap(find.byKey(const ValueKey('detail_close_button')));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Edit transaction'), findsOneWidget);

      // Cancel reverts the field and leaves the stored amount untouched.
      await tester.tap(find.byKey(const ValueKey('detail_edit_toggle_button')));
      await tester.pumpAndSettle();
      expect((await db.transactionDao.findById('t-edit'))!.amountPesewas, 5000);
      await tester.tap(find.byKey(const ValueKey('detail_edit_toggle_button')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('detail_amount_field')),
            )
            .controller!
            .text,
        '50.00',
      );

      // Discard closes the sheet in one step.
      await tester.enterText(
        find.byKey(const ValueKey('detail_amount_field')),
        '75.00',
      );
      await tester.tap(find.byKey(const ValueKey('detail_close_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detail_discard_confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('Edit transaction'), findsNothing);
      expect((await db.transactionDao.findById('t-edit'))!.amountPesewas, 5000);
    },
  );

  testWidgets('F-3 a note-only edit is guarded on Back, scrim tap and drag', (
    tester,
  ) async {
    await insertOutflow(id: 't-note', amountPesewas: 5000, note: 'lunch');
    await pumpApp(tester);

    await tester.tap(find.text('KOFI STORES'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('detail_edit_toggle_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('detail_note_field')),
      'dinner',
    );
    await tester.pump();

    // System Back.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();

    // Scrim tap.
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();

    // A downward drag on the form does not dismiss the sheet.
    await tester.drag(
      find.byKey(const ValueKey('detail_note_field')),
      const Offset(0, 500),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit transaction'), findsOneWidget);
    expect((await db.transactionDao.findById('t-note'))!.note, 'lunch');
  });

  testWidgets(
    'F-5 a denied permission leads to Settings steps instead of a dead end',
    (tester) async {
      await db.appStateDao.setSmsPermissionState(SmsPermissionState.denied);
      bridge.permissionGranted = false;
      bridge.denyRequests = true;
      await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('today_permission_banner')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('enable_capture_allow_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Android did not allow SMS access.'), findsOneWidget);
      expect(find.text('2. Tap Permissions, then SMS.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('enable_capture_settings_button')),
        findsOneWidget,
      );
    },
  );
}
