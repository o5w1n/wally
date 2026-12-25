import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/ui/shell/wally_dock.dart';
import 'package:wally_mobile/ui/shared/wally_mascot.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/shared/transaction_row.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_mobile/ui/today/today_hero.dart';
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

  Future<void> pumpApp(WidgetTester tester, {DateTime? now}) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(bridge),
          clockProvider.overrideWithValue(() => now ?? fixedNow),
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
      expect(find.byKey(const ValueKey('today_cycle_strip')), findsNothing);
      expect(
        find.byKey(const ValueKey('today_momo_balance_row')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('today_cash_pool_row')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('today_momo_balance_row')),
          matching: find.text('Spending'),
        ),
        findsOneWidget,
      );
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
      expect(
        find.byKey(const ValueKey('today_momo_balance_row')),
        findsOneWidget,
      );
      expect(find.text('GH₵100'), findsOneWidget);
      expect(find.text('On track'), findsOneWidget);
      expect(find.text('10 days left'), findsOneWidget);
      expect(find.text('GH₵2,500.00'), findsOneWidget);
      expect(find.textContaining('as of today at 09:00'), findsOneWidget);

      // Toggle balance blur -> masks amounts without extra blur banner copy.
      await tester.tap(find.byKey(const ValueKey('today_balance_blur_button')));
      await tester.pumpAndSettle();
      expect(find.text('GH₵ ••••'), findsWidgets);
      expect(find.text('Amounts hidden for privacy'), findsNothing);
      expect(find.textContaining('tap eye icon to show'), findsNothing);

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
      expect(find.byKey(const ValueKey('sort_summary')), findsOneWidget);
      expect(find.text('Kwame Boateng'), findsWidgets);

      // Close SortSheet and inspect Today screen badges & over-budget copy.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Over by GH₵30.75'), findsOneWidget);
      expect(find.text('10 days left'), findsOneWidget);
      expect(find.text('1 to sort'), findsOneWidget);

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
      expect(find.textContaining('No activity yet'), findsNothing);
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
    'F-3 Cancel in edit mode reverts, and Back asks before discarding',
    (tester) async {
      await insertOutflow(id: 't-edit', amountPesewas: 5000);
      await pumpApp(tester);

      await tester.ensureVisible(find.text('Kofi Stores'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kofi Stores'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('detail_edit_toggle_button')));
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Done'), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('detail_amount_field')),
        '75.00',
      );
      await tester.pump();
      // Edit mode has one way out (Cancel); Back still asks first.
      await tester.binding.handlePopRoute();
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
      await tester.pump();
      // Edit mode has one way out (Cancel); Back still asks first.
      await tester.binding.handlePopRoute();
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

    await tester.ensureVisible(find.text('Kofi Stores'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kofi Stores'));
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

  testWidgets(
    'Today shows how the budget is going, hero To Sort pill, and MoMo balance row linking to Spending',
    (tester) async {
      await db.budgetPlanDao.updatePlan(budgetPesewas: 200000);
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-butter-1',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|butter1',
          type: const Value(TransactionType.transferOut),
          direction: Direction.outflow,
          amountPesewas: 168000,
          balanceAfterPesewas: const Value(164000),
          counterpartyName: const Value('AMA MENSAH'),
          occurredAt: DateTime.utc(2026, 12, 22, 10, 0).millisecondsSinceEpoch,
          categoryId: DefaultCategoryIds.notSortedYet,
          source: TxnSource.smsBackfill,
          createdAt: DateTime.utc(2026, 12, 22, 10, 0).millisecondsSinceEpoch,
          updatedAt: DateTime.utc(2026, 12, 22, 10, 0).millisecondsSinceEpoch,
        ),
      );
      await db.rawMessageDao.insertRaw(
        RawMessagesCompanion.insert(
          id: 'raw-today-1',
          sender: 'MobileMoney',
          body: 'Unrecognised sample GHS 10.00.',
          bodyHash: 'hash-today-1',
          receivedAt: DateTime.utc(2026, 12, 22, 10, 0).millisecondsSinceEpoch,
          parseStatus: ParseStatus.unrecognised,
          parserVersion: 3,
        ),
      );

      await pumpApp(tester);

      expect(find.text('1 Dec - 31 Dec'), findsNothing);
      // 84% of the budget gone with 22 of 31 days used: words, not a new colour.
      expect(find.text('GH₵260 over an even pace'), findsOneWidget);
      expect(find.text('10 days left'), findsOneWidget);

      final pill = find.byKey(const ValueKey('today_to_sort_badge'));
      expect(
        find.descendant(of: find.byType(TodayHeroFrame), matching: pill),
        findsOneWidget,
      );
      expect(find.text('1 to sort'), findsOneWidget);
      // Wally and the button end on the same right edge, however short the
      // amount beside Wally is.
      expect(
        tester.getTopRight(find.byType(WallyMascot)).dx,
        tester.getTopRight(pill).dx,
      );
      expect(
        tester.getTopLeft(pill).dx,
        tester.getTopLeft(find.byKey(const ValueKey('today_summary_card'))).dx +
            16,
      );
      expect(
        find.byKey(const ValueKey('today_unrecognised_badge')),
        findsOneWidget,
      );

      final balanceRow = find.byKey(const ValueKey('today_momo_balance_row'));
      expect(balanceRow, findsOneWidget);
      expect(
        find.descendant(of: balanceRow, matching: find.text('GH₵1,640.00')),
        findsOneWidget,
      );

      await tester.ensureVisible(balanceRow);
      await tester.pumpAndSettle();
      await tester.tap(balanceRow);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('spending_by_category_screen')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Calm celebration card appears when To Sort clears and when previous cycle ended under budget (including blur & reduced motion)',
    (tester) async {
      await db.budgetPlanDao.updatePlan(budgetPesewas: 240000);
      final novTs = DateTime.utc(2026, 11, 20, 12, 0).millisecondsSinceEpoch;
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-nov-under',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|nov1',
          type: const Value(TransactionType.billPayment),
          direction: Direction.outflow,
          amountPesewas: 221500,
          counterpartyName: const Value('ECG'),
          occurredAt: novTs,
          categoryId: DefaultCategoryIds.utilitiesBills,
          source: TxnSource.smsBackfill,
          createdAt: novTs,
          updatedAt: novTs,
        ),
      );

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      // Day 2 of the new cycle is inside the 3-day celebration window.
      await pumpApp(tester, now: DateTime.utc(2026, 12, 2, 12, 0));

      expect(
        find.byKey(const ValueKey('today_celebration_card')),
        findsOneWidget,
      );
      expect(find.text('November finished under budget'), findsOneWidget);
      expect(find.text('You stayed GH₵185 under budget.'), findsOneWidget);

      // Hiding every amount masks the saved one on the celebration card too.
      await db.appStateDao.setBalanceBlur(true);
      await tester.pumpAndSettle();
      expect(find.text('You stayed under budget.'), findsOneWidget);

      // Dismiss hides the celebration card for the session.
      await tester.tap(find.byKey(const ValueKey('today_celebration_dismiss')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('today_celebration_card')),
        findsNothing,
      );

      // Clearing the last To Sort item shows the "All sorted" celebration.
      await tester.tap(find.byKey(const ValueKey('today_balance_blur_button')));
      await tester.pumpAndSettle();
      final decTs = DateTime.utc(2026, 12, 2, 10, 0).millisecondsSinceEpoch;
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't-clear-1',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|clear1',
          type: const Value(TransactionType.transferOut),
          direction: Direction.outflow,
          amountPesewas: 2000,
          counterpartyName: const Value('KWAME'),
          occurredAt: decTs,
          categoryId: DefaultCategoryIds.notSortedYet,
          source: TxnSource.smsLive,
          createdAt: decTs,
          updatedAt: decTs,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 to sort'), findsOneWidget);

      await db.transactionDao.updateParsedFields(
        't-clear-1',
        TransactionsCompanion(
          categoryId: const Value(DefaultCategoryIds.foodMarket),
          updatedAt: Value(decTs + 1000),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('today_celebration_card')),
        findsOneWidget,
      );
      expect(find.text('All sorted'), findsOneWidget);
    },
  );

  testWidgets('Cycle-end celebration hides on day 4 of the new cycle', (
    tester,
  ) async {
    await db.budgetPlanDao.updatePlan(budgetPesewas: 240000);
    final novTs = DateTime.utc(2026, 11, 20, 12, 0).millisecondsSinceEpoch;
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: 't-nov-day4',
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|novDay4',
        type: const Value(TransactionType.billPayment),
        direction: Direction.outflow,
        amountPesewas: 200000,
        counterpartyName: const Value('ECG'),
        occurredAt: novTs,
        categoryId: DefaultCategoryIds.utilitiesBills,
        source: TxnSource.smsBackfill,
        createdAt: novTs,
        updatedAt: novTs,
      ),
    );

    await pumpApp(tester, now: DateTime.utc(2026, 12, 4, 12, 0));

    expect(find.byKey(const ValueKey('today_celebration_card')), findsNothing);
  });

  testWidgets(
    'Today pins a status-bar backdrop that switches from hero colour to page when scrolled past hero',
    (tester) async {
      await db.budgetPlanDao.updatePlan(budgetPesewas: 500000);
      for (var i = 0; i < 6; i++) {
        final ts = DateTime.utc(2026, 12, 22, 10 - i, 0).millisecondsSinceEpoch;
        await db.transactionDao.insertTransaction(
          TransactionsCompanion.insert(
            id: 't-scroll-$i',
            provider: 'MTN_MOMO',
            dedupKey: 'MTN_MOMO|scroll$i',
            type: const Value(TransactionType.transferOut),
            direction: Direction.outflow,
            amountPesewas: 1500,
            counterpartyName: Value('VENDOR $i'),
            occurredAt: ts,
            categoryId: DefaultCategoryIds.foodMarket,
            source: TxnSource.smsBackfill,
            createdAt: ts,
            updatedAt: ts,
          ),
        );
      }

      tester.view.physicalSize = const Size(1080, 1350);
      tester.view.padding = const FakeViewPadding(top: 144);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await pumpApp(tester);

      final backdropFinder = find.byKey(
        const ValueKey('today_status_bar_backdrop'),
      );
      // Sections are separated by space; hairlines only sit inside cards,
      // inset under the row text.
      final dividers = tester.widgetList<Divider>(
        find.descendant(
          of: find.byKey(const ValueKey('today_screen')),
          matching: find.byType(Divider),
        ),
      );
      expect(dividers.every((d) => (d.indent ?? 0) > 0), isTrue);
      expect(backdropFinder, findsOneWidget);
      expect(
        tester.widget<ColoredBox>(backdropFinder).color,
        todayHeroFillColor(Brightness.light),
      );

      await tester.drag(find.byType(ListView).first, const Offset(0, -450));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('today_screen')),
          matching: find.byType(TransactionRow, skipOffstage: false),
        ),
        findsNWidgets(3),
      );
      expect(
        tester.widget<ColoredBox>(backdropFinder).color,
        WallyBrandPalette.light.page,
      );
    },
  );

  testWidgets('Hiding Wally in Settings removes him everywhere (MAS-5)', (
    tester,
  ) async {
    await db.budgetPlanDao.updatePlan(budgetPesewas: 5000);
    await db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: 'over',
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|over',
        direction: Direction.outflow,
        amountPesewas: 9000,
        occurredAt: fixedNow.millisecondsSinceEpoch - 1000,
        categoryId: DefaultCategoryIds.foodMarket,
        source: TxnSource.smsLive,
        createdAt: 0,
        updatedAt: 0,
      ),
    );
    await pumpApp(tester);
    Finder tab(String name) =>
        find.descendant(of: find.byType(WallyDock), matching: find.text(name));
    double heroTextWidth() =>
        tester.getSize(find.byKey(const ValueKey('today_safe_amount'))).width;

    expect(find.byKey(const ValueKey('today_wally')), findsOneWidget);
    final besideWally = heroTextWidth();

    await tester.tap(tab('Settings'));
    await tester.pumpAndSettle();
    final toggle = find.byKey(const ValueKey('settings_show_wally_switch'));
    await tester.scrollUntilVisible(
      toggle,
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect((await db.appStateDao.getState()).showWally, isFalse);

    await tester.tap(tab('Today'));
    await tester.pumpAndSettle();
    expect(find.byType(WallyMascot), findsNothing);
    // The hero takes back the 84dp slot and its 8dp gap.
    expect(heroTextWidth(), besideWally + 92);

    await tester.tap(tab('Activity'));
    await tester.pumpAndSettle();
    for (final name in ['To sort', 'Unrecognised']) {
      await tester.tap(
        find.descendant(
          of: find.byType(TabBar),
          matching: find.textContaining(name),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(WallyMascot), findsNothing);
    }
    expect(find.text('No unrecognised MoMo messages'), findsOneWidget);
  });

  for (final (label, spent, shown, hidden) in [
    ('on track', 100000, 'On track', 'On track'),
    ('over pace', 168000, 'GH₵260 over an even pace', 'Over an even pace'),
    ('over budget', 205485, 'Over by GH₵54.85', 'Over budget'),
  ]) {
    testWidgets('Today says $label in words and its top stays green', (
      tester,
    ) async {
      final spokenStates = {
        'on track': 'On track',
        'over pace': '260 cedis over an even pace',
        'over budget': 'Over budget by 54 cedis 85 pesewas',
      };
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(360 * 3, 800 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await db.budgetPlanDao.updatePlan(budgetPesewas: 200000);
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 'pace',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|pace',
          direction: Direction.outflow,
          amountPesewas: spent,
          occurredAt: fixedNow.millisecondsSinceEpoch - 1000,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.smsLive,
          createdAt: 0,
          updatedAt: 0,
        ),
      );
      await pumpApp(tester);

      final chip = find.byKey(const ValueKey('today_pace_chip'));
      Finder inChip(String text) =>
          find.descendant(of: chip, matching: find.text(text));
      expect(inChip(shown), findsOneWidget);
      expect(find.text('10 days left'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(spokenStates[label]!))),
        findsWidgets,
      );
      expect(
        tester
            .widget<ColoredBox>(
              find
                  .descendant(
                    of: find.byType(TodayHeroFrame),
                    matching: find.byType(ColoredBox),
                  )
                  .first,
            )
            .color,
        todayHeroFillColor(Brightness.light),
      );
      expect(
        tester.getRect(chip).overlaps(tester.getRect(find.byType(WallyMascot))),
        isFalse,
      );

      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(chip).right, lessThanOrEqualTo(360));
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('today_balance_blur_button')));
      await tester.pumpAndSettle();
      expect(inChip(hidden), findsOneWidget);
      expect(
        find.descendant(of: chip, matching: find.textContaining('GH₵')),
        findsNothing,
      );
      semantics.dispose();
    });
  }
}
