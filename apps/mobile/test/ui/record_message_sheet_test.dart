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
  late ProviderContainer container;
  final fixedNow = DateTime.utc(2026, 12, 22, 12);
  final receivedAt = DateTime.utc(2026, 12, 20, 9, 30).millisecondsSinceEpoch;
  const airtime =
      'You bought MTN BUNDLE for GHS 5.00. Current Balance: GHS 90.00.';

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
    await db.appStateDao.markGuideSeen(WallyGuide.unrecognised);
  });

  tearDown(() => db.close());

  Future<void> addMessage(String body) => db.rawMessageDao.insertRaw(
    RawMessagesCompanion.insert(
      id: 'raw',
      sender: 'MobileMoney',
      body: body,
      bodyHash: 'hash',
      receivedAt: receivedAt,
      parseStatus: ParseStatus.unrecognised,
      parserVersion: const MtnMomoParser().version,
    ),
  );

  Future<void> openTab(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411, 1100);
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
    container = ProviderScope.containerOf(
      tester.element(find.byType(WallyApp)),
    );
    await tester.ensureVisible(k('today_unrecognised_badge'));
    await tester.pumpAndSettle();
    await tester.tap(k('today_unrecognised_badge'));
    await tester.pumpAndSettle();
  }

  Future<void> openForm(WidgetTester tester) async {
    await tester.tap(k('unrecognised_row_raw'));
    await tester.pumpAndSettle();
    await tester.tap(k('record_unrecognised_button'));
    await tester.pumpAndSettle();
  }

  String amountText(WidgetTester tester) => tester
      .widget<EditableText>(
        find.descendant(
          of: k('manual_amount_field'),
          matching: find.byType(EditableText),
        ),
      )
      .controller
      .text;

  testWidgets('each row starts with its message, not the sender', (
    tester,
  ) async {
    await addMessage(airtime);
    await openTab(tester);
    expect(find.text(airtime), findsOneWidget);
    expect(find.text('MobileMoney'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('Unrecognised message.*You bought')),
      findsOneWidget,
    );
  });

  testWidgets('with amounts hidden, a row says nothing of the message', (
    tester,
  ) async {
    await db.appStateDao.setBalanceBlur(true);
    await addMessage(airtime);
    await openTab(tester);
    expect(find.textContaining('You bought'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('You bought')), findsNothing);
    expect(find.text('Message hidden'), findsOneWidget);
  });

  testWidgets('recording starts from the message and saves one entry', (
    tester,
  ) async {
    await addMessage(airtime);
    await openTab(tester);
    container.read(quickLogDraftSessionProvider.notifier).setDraft('35 waakye');
    await openForm(tester);

    expect(amountText(tester), '5.00');
    expect(k('recording_message'), findsOneWidget);
    expect(k('quick_log_mode_toggle'), findsNothing);
    expect(k('manual_cash_pool_switch'), findsNothing);
    // The category picked from the message is in view, not off to the side.
    final chip = k('manual_cat_chip_airtime_data');
    expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
    expect(tester.getRect(chip).right, lessThan(411));

    await tester.tap(k('manual_save_button'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    final txn = (await db.select(db.transactions).get()).single;
    expect(txn.amountPesewas, 500);
    expect(txn.direction, Direction.outflow);
    expect(txn.categoryId, DefaultCategoryIds.airtimeData);
    expect(txn.occurredAt, receivedAt);
    expect(txn.note, isNull);
    expect(
      (await db.rawMessageDao.findById('raw'))!.parseStatus,
      ParseStatus.parsed,
    );
    expect(find.text('No unrecognised MoMo messages'), findsOneWidget);
    // Someone's half-typed quick log is still there.
    expect(container.read(quickLogDraftSessionProvider), '35 waakye');
  });

  testWidgets('recording can be undone', (tester) async {
    await addMessage(airtime);
    await openTab(tester);
    await openForm(tester);
    await tester.tap(k('manual_save_button'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Recorded GH₵5.00 expense'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(k('unrecognised_row_raw'), findsOneWidget);
  });

  testWidgets('a payment with no clear purpose lands in To sort', (
    tester,
  ) async {
    await addMessage('New wording: GHS 12.00 sent to KOFI.');
    await openTab(tester);
    await openForm(tester);
    await tester.tap(k('manual_save_button'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(
      (await db.select(db.transactions).get()).single.categoryId,
      DefaultCategoryIds.notSortedYet,
    );
  });

  testWidgets('an unclear amount is left for the user to type', (tester) async {
    await addMessage('Your Current Balance: GHS 90.00.');
    await openTab(tester);
    await openForm(tester);
    expect(amountText(tester), isEmpty);
    expect(
      tester.widget<FilledButton>(k('manual_save_button')).onPressed,
      isNull,
    );
  });

  testWidgets('with amounts hidden, the form keeps the message covered', (
    tester,
  ) async {
    await db.appStateDao.setBalanceBlur(true);
    await addMessage(airtime);
    await openTab(tester);
    await openForm(tester);
    expect(find.textContaining('You bought'), findsNothing);
    // The amount has to be checked against it, so it can be uncovered here.
    await tester.tap(k('recording_reveal_button'));
    await tester.pumpAndSettle();
    expect(find.text(airtime), findsOneWidget);
  });

  testWidgets('a long message and a large amount fit a small phone at twice '
      'the text size', (tester) async {
    await addMessage(
      'New wording: you have moved GHS 1,250.00 to KOFI ADJEI MENSAH on '
      '2026-12-20 09:30:00. Fee charged: GHS 0.00. Current Balance: '
      'GHS 90.00. Reference: school fees. Transaction Id: 90000000112. '
      'Never share your PIN with anyone.',
    );
    await openTab(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(360, 740);
    await tester.pumpAndSettle();
    await tester.tap(k('unrecognised_row_raw'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(k('record_unrecognised_button'));
    await tester.tap(k('record_unrecognised_button'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(k('manual_save_button'));
    await tester.pumpAndSettle();
    await tester.tap(k('manual_save_button'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(
      (await db.select(db.transactions).get()).single.amountPesewas,
      125000,
    );
    expect(tester.takeException(), isNull);
  });
}
