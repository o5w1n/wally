import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/shell/wally_dock.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';

void main() {
  late WallyDatabase db;
  Finder k(String key) => find.byKey(ValueKey(key));

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
    await db.appStateDao.setOnboardingDone(true);
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
  });
  tearDown(() => db.close());

  Future<void> addMessages(int count) async {
    for (var i = 0; i < count; i++) {
      await db.rawMessageDao.insertRaw(
        RawMessagesCompanion.insert(
          id: 'm$i',
          sender: 'MobileMoney',
          body: 'Wording that is new to Wally, number $i',
          bodyHash: 'm$i',
          receivedAt: DateTime.utc(
            2026,
            12,
            21,
            9,
            59 - i,
          ).millisecondsSinceEpoch,
          parseStatus: ParseStatus.unrecognised,
          parserVersion: MtnMomoParser().version,
        ),
      );
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openTab(WidgetTester tester, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(320 * 3, 700 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(FakeSmsBridge()),
          clockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 21, 12)),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
    final badge = k('today_unrecognised_badge');
    await tester.scrollUntilVisible(
      badge,
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.ensureVisible(badge);
    await tester.pumpAndSettle();
    await tap(tester, badge);
  }

  Future<Set<String>> left() async => {
    for (final raw in await db.rawMessageDao.listByStatus(
      ParseStatus.unrecognised,
    ))
      raw.id,
  };

  testWidgets('picks some messages, dismisses them and can undo', (
    tester,
  ) async {
    await addMessages(3);
    await openTab(tester);
    await tap(tester, k('unrecognised_select'));
    final dismiss = k('unrecognised_dismiss_picked');
    expect(tester.widget<FilledButton>(dismiss).onPressed, isNull);

    // A tap picks now, instead of opening the message.
    await tap(tester, k('unrecognised_row_m0'));
    await tap(tester, k('unrecognised_row_m2'));
    await tap(tester, k('unrecognised_row_m1'));
    await tap(tester, k('unrecognised_row_m1'));
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Dismiss 2'), findsOneWidget);
    expect(
      tester.getBottomLeft(dismiss).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(WallyDock)).dy),
    );

    await tap(tester, dismiss);
    expect(await left(), {'m1'});
    expect(dismiss, findsNothing);
    expect(find.text('2 messages dismissed'), findsOneWidget);

    await tap(tester, find.text('Undo'));
    expect(await left(), {'m0', 'm1', 'm2'});
  });

  testWidgets('a long press starts picking, and back or Cancel stops it', (
    tester,
  ) async {
    await addMessages(2);
    await openTab(tester);
    await tester.ensureVisible(k('unrecognised_row_m1'));
    await tester.pumpAndSettle();
    await tester.longPress(k('unrecognised_row_m1'));
    await tester.pumpAndSettle();
    expect(find.text('Dismiss 1'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(k('unrecognised_dismiss_picked'), findsNothing);
    expect(k('unrecognised_row_m1'), findsOneWidget);

    await tap(tester, k('unrecognised_select'));
    await tap(tester, k('unrecognised_select_cancel'));
    expect(k('unrecognised_dismiss_picked'), findsNothing);
    expect(await left(), {'m0', 'm1'});
  });

  testWidgets('Select all takes the lot, at 2x text too', (tester) async {
    await addMessages(12);
    await openTab(tester, textScale: 2);
    await tap(tester, k('unrecognised_select'));
    await tap(tester, k('unrecognised_select_all'));
    expect(find.text('Dismiss 12'), findsOneWidget);
    await tap(tester, k('unrecognised_select_all'));
    expect(find.text('Dismiss 12'), findsNothing);
    await tap(tester, k('unrecognised_select_all'));
    await tap(tester, k('unrecognised_dismiss_picked'));
    expect(await left(), isEmpty);
    expect(find.text('No unrecognised MoMo messages'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
