import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/daily_reminder.dart';
import 'package:wally_mobile/ingest/daily_reminder_entrypoint.dart';
import 'package:wally_mobile/ingest/reminder_bridge.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/lock/app_lock_gate.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_reminder_bridge.dart';
import '../support/fake_sms_bridge.dart';

void main() {
  late WallyDatabase db;
  late FakeSmsBridge sms;
  late FakeReminderBridge reminders;
  final now = DateTime.utc(2026, 12, 24, 21);

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
    sms = FakeSmsBridge();
    reminders = FakeReminderBridge();
  });

  tearDown(() async {
    await sms.dispose();
    await db.close();
  });

  Future<void> addSend(String id) => db.transactionDao.insertTransaction(
    TransactionsCompanion.insert(
      id: id,
      provider: 'MTN_MOMO',
      dedupKey: 'MTN_MOMO|$id',
      type: const Value(TransactionType.transferOut),
      direction: Direction.outflow,
      amountPesewas: 4500,
      counterpartyName: const Value('KWAME BOATENG'),
      occurredAt: now.millisecondsSinceEpoch,
      categoryId: DefaultCategoryIds.notSortedYet,
      source: TxnSource.smsLive,
      createdAt: now.millisecondsSinceEpoch,
      updatedAt: now.millisecondsSinceEpoch,
    ),
  );

  Future<void> pumpApp(WidgetTester tester) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(sms),
          reminderBridgeProvider.overrideWithValue(reminders),
          clockProvider.overrideWithValue(() => now),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reopen(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(key('nav_settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('settings_daily_reminder_switch'));
    await tester.pumpAndSettle();
  }

  group('what it says', () {
    setUp(() => db.appStateDao.setDailyReminder(enabled: true));

    test('asks about cash when nothing needs sorting', () async {
      final reminder = await loadDailyReminder(db);
      expect(reminder!.title, 'Spent any cash today?');
      expect(reminder.target, ReminderTarget.quickLog);
    });

    test('counts the sends to sort, with no name or amount', () async {
      await addSend('a');
      expect((await loadDailyReminder(db))!.title, '1 send to sort');
      await addSend('b');
      await addSend('c');
      final reminder = await loadDailyReminder(db);
      expect(reminder!.title, '3 sends to sort');
      expect(reminder.target, ReminderTarget.toSort);
    });

    test('says nothing when off or before setup is done', () async {
      await db.appStateDao.setOnboardingDone(false);
      expect(await loadDailyReminder(db), isNull);
      await db.appStateDao.setOnboardingDone(true);
      await db.appStateDao.setDailyReminder(enabled: false);
      expect(await loadDailyReminder(db), isNull);
    });
  });

  testWidgets('the channel carries the text, target and time Android expects', (
    tester,
  ) async {
    const channel = MethodChannel('com.wally/sms_bridge');
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'consumeReminderTarget' ? 'quick_log' : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    const bridge = MethodChannelReminderBridge();

    await bridge.complete(DailyReminder.forQueue(2));
    await bridge.complete(null);
    await bridge.setDailyReminder(1230);
    expect(await bridge.consumeTarget(), ReminderTarget.quickLog);

    expect(calls[0].arguments, {
      'title': '2 sends to sort',
      'target': 'to_sort',
    });
    expect(calls[1].arguments, {'title': null, 'target': null});
    expect(calls[2].arguments, {'minuteOfDay': 1230});
  });

  testWidgets('is off by default, and turns on at 20:00 and off again', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(reminders.scheduled, isEmpty);
    await openSettings(tester);
    expect(key('settings_reminder_time_tile'), findsNothing);

    await tester.tap(key('settings_daily_reminder_switch'));
    await tester.pumpAndSettle();
    expect(reminders.scheduled, [1200]);
    expect((await db.appStateDao.getState()).dailyReminderEnabled, isTrue);
    expect(find.text('20:00'), findsOneWidget);

    await tester.tap(key('settings_daily_reminder_switch'));
    await tester.pumpAndSettle();
    expect(reminders.scheduled, [1200, null]);
    expect((await db.appStateDao.getState()).dailyReminderEnabled, isFalse);
    expect(key('settings_reminder_time_tile'), findsNothing);
  });

  testWidgets('a new time is saved and booked', (tester) async {
    await db.appStateDao.setDailyReminder(enabled: true);
    await pumpApp(tester);
    await openSettings(tester);
    await tester.ensureVisible(key('settings_reminder_time_tile'));
    await tester.pumpAndSettle();
    await tester.tap(key('settings_reminder_time_tile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, '18');
    await tester.enterText(fields.last, '45');
    await tester.tap(find.text('Set time'));
    await tester.pumpAndSettle();

    expect(reminders.scheduled.last, 18 * 60 + 45);
    expect((await db.appStateDao.getState()).dailyReminderMinute, 18 * 60 + 45);
    expect(find.text('18:45'), findsOneWidget);
  });

  testWidgets('a failed change is reported and not saved', (tester) async {
    reminders.failToSchedule = true;
    await pumpApp(tester);
    await openSettings(tester);
    await tester.tap(key('settings_daily_reminder_switch'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not change the daily reminder. Try again.'),
      findsOneWidget,
    );
    expect((await db.appStateDao.getState()).dailyReminderEnabled, isFalse);
  });

  testWidgets('offers to turn notifications on when Android blocks it', (
    tester,
  ) async {
    reminders.allowed = false;
    await pumpApp(tester);
    await openSettings(tester);
    expect(key('settings_notifications_tile'), findsNothing);
    await tester.tap(key('settings_daily_reminder_switch'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(key('settings_notifications_tile'));
    await tester.pumpAndSettle();
    await tester.tap(key('settings_notifications_tile'));
    expect(sms.openNotificationSettingsCalls, 1);

    reminders.allowed = true;
    await reopen(tester);
    expect(key('settings_notifications_tile'), findsNothing);
  });

  testWidgets('opening Wally books the reminder again', (tester) async {
    await db.appStateDao.setDailyReminder(enabled: true, minuteOfDay: 1125);
    await pumpApp(tester);
    expect(reminders.scheduled, [1125]);
  });

  testWidgets('a tapped cash reminder opens one quick-log sheet', (
    tester,
  ) async {
    reminders.tappedTarget = ReminderTarget.quickLog;
    await pumpApp(tester);
    expect(find.byType(BottomSheet), findsOneWidget);

    reminders.tappedTarget = ReminderTarget.quickLog;
    await reopen(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('a tapped sort reminder opens To sort over a pushed screen', (
    tester,
  ) async {
    await addSend('a');
    await pumpApp(tester);
    await openSettings(tester);
    await tester.scrollUntilVisible(key('settings_privacy_tile'), 100);
    await tester.ensureVisible(key('settings_privacy_tile'));
    await tester.pumpAndSettle();
    await tester.tap(key('settings_privacy_tile'));
    await tester.pumpAndSettle();
    expect(key('settings_screen'), findsNothing);

    reminders.tappedTarget = ReminderTarget.toSort;
    await reopen(tester);
    final tabs = tester.widget<TabBar>(find.byType(TabBar)).controller!;
    expect(tabs.index, 1);
    expect(find.text('Kwame Boateng').hitTestable(), findsWidgets);
  });

  testWidgets('with app lock on, a tapped reminder waits for the unlock', (
    tester,
  ) async {
    await db.appStateDao.setAppLockEnabled(true);
    reminders.tappedTarget = ReminderTarget.quickLog;
    await pumpApp(tester);
    expect(key('app_lock_screen'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);

    ProviderScope.containerOf(tester.element(key('app_lock_screen')))
        .read(appLockUnlockedProvider.notifier)
        .unlock();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('every tap on the reminder reaches To sort', (tester) async {
    await addSend('a');
    await pumpApp(tester);
    TabController tabs() =>
        tester.widget<TabBar>(find.byType(TabBar)).controller!;
    for (var tap = 0; tap < 2; tap++) {
      reminders.tappedTarget = ReminderTarget.toSort;
      await reopen(tester);
      expect(tabs().index, 1);
      await tester.tap(
        find.descendant(of: find.byType(TabBar), matching: find.text('All')),
      );
      await tester.pumpAndSettle();
      expect(tabs().index, 0);
      await tester.tap(key('nav_today'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Settings fits at double text size with the reminder on', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await db.appStateDao.setDailyReminder(enabled: true);
    await pumpApp(tester);
    await tester.tap(key('nav_settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(key('settings_reminder_time_tile'), 100);
    expect(tester.takeException(), isNull);
  });
}
