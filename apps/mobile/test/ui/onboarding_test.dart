import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/ingest/sms_bridge.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/onboarding/first_scan_screen.dart';
import 'package:wally_mobile/ui/onboarding/restricted_settings_screen.dart';
import 'package:wally_mobile/ui/onboarding/wally_mascot_mark.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_mobile/ui/today/today_screen.dart';

import '../support/montserrat.dart';

class _FakeSmsBridge implements SmsBridge {
  bool permissionGranted = false;
  PermissionRequestOutcome nextRequestOutcome = PermissionRequestOutcome.denied;
  List<InboxSmsRecord> inboxRecords = [];
  List<PendingSmsRecord> pendingQueue = [];
  Completer<void>? openCursorGate;
  Completer<void>? secondPageGate;

  int requestPermissionCalls = 0;
  int checkPermissionCalls = 0;
  int openAppSettingsCalls = 0;
  int scheduleDailyCatchUpCalls = 0;
  bool notificationPermissionGranted = true;
  bool nextNotificationPermissionResult = true;
  int checkNotificationPermissionCalls = 0;
  int requestNotificationPermissionCalls = 0;

  int _cursorOffset = 0;
  int _pageCalls = 0;
  List<InboxSmsRecord> _filtered = const [];

  @override
  Future<bool> checkPermission() async {
    checkPermissionCalls += 1;
    return permissionGranted;
  }

  @override
  Future<PermissionRequestOutcome> requestPermission() async {
    requestPermissionCalls += 1;
    if (nextRequestOutcome == PermissionRequestOutcome.granted) {
      permissionGranted = true;
    }
    return nextRequestOutcome;
  }

  @override
  Future<bool> openAppSettings() async {
    openAppSettingsCalls += 1;
    return true;
  }

  @override
  Future<int> openInboxCursor({
    required List<String> senders,
    int? sinceUtcMs,
  }) async {
    if (openCursorGate != null) {
      await openCursorGate!.future;
    }
    final allowed = senders.map((s) => s.trim().toLowerCase()).toSet();
    _filtered =
        inboxRecords
            .where(
              (r) =>
                  allowed.contains(r.address.trim().toLowerCase()) &&
                  (sinceUtcMs == null || r.dateUtcMs > sinceUtcMs),
            )
            .toList()
          ..sort((a, b) => a.dateUtcMs.compareTo(b.dateUtcMs));
    _cursorOffset = 0;
    _pageCalls = 0;
    return _filtered.length;
  }

  @override
  Future<List<InboxSmsRecord>> nextInboxPage({int pageSize = 200}) async {
    _pageCalls += 1;
    if (_pageCalls == 2 && secondPageGate != null) {
      await secondPageGate!.future;
    }
    if (_cursorOffset >= _filtered.length) {
      return const [];
    }
    final end = (_cursorOffset + pageSize).clamp(0, _filtered.length);
    final page = _filtered.sublist(_cursorOffset, end);
    _cursorOffset = end;
    return page;
  }

  @override
  Future<void> closeInboxCursor() async {}

  @override
  Future<List<PendingSmsRecord>> stagePendingSms() async =>
      List<PendingSmsRecord>.from(pendingQueue);

  @override
  Future<void> ackPendingSms() async => pendingQueue.clear();

  @override
  Future<void> scheduleDailyCatchUp() async {
    scheduleDailyCatchUpCalls += 1;
  }

  @override
  Future<bool> checkNotificationPermission() async {
    checkNotificationPermissionCalls += 1;
    return notificationPermissionGranted;
  }

  @override
  Future<bool> requestNotificationPermission() async {
    requestNotificationPermissionCalls += 1;
    notificationPermissionGranted = nextNotificationPermissionResult;
    return notificationPermissionGranted;
  }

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
  setUpAll(loadMontserrat);

  const sampleSms1 =
      'Payment made for GHS 40.00 to KOFI ADJEI MENSAH. '
      'Current Balance: GHS 801.53. Available Balance: GHS 801.53. '
      'Reference: Food. Transaction ID: 90007948831. '
      'Fee charged: GHS 0.00 TAX charged: GHS 0.00.';

  const sampleSms2 =
      'Payment received for GHS 3.00 from JOHN DOE Current Balance: GHS 4.00 . '
      'Available Balance: GHS 4.00. Reference: Data from VODAFONE. '
      'Transaction ID: 87594203330. TRANSACTION FEE: 0.00';

  late WallyDatabase db;
  late _FakeSmsBridge bridge;

  setUp(() {
    db = WallyDatabase.inMemory();
    bridge = _FakeSmsBridge();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpWallyApp(WidgetTester tester, {bool settle = true}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(bridge),
        ],
        child: const WallyApp(),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> openDisclosure(WidgetTester tester) async {
    await pumpWallyApp(tester);
    final getStarted = find.byKey(const ValueKey('welcome_skip_button'));
    if (getStarted.evaluate().isNotEmpty) {
      await tester.tap(getStarted);
      await tester.pumpAndSettle();
    }
  }

  group('Onboarding splash, carousel & permission flows', () {
    testWidgets(
      'first launch plays 3.2s splash from paper, hands off to one welcome step, and tap skips',
      (tester) async {
        await pumpWallyApp(tester, settle: false);

        expect(
          find.byKey(const ValueKey('onboarding_splash_screen')),
          findsOneWidget,
        );
        final splashScaffold = tester.widget<Scaffold>(
          find.byKey(const ValueKey('onboarding_splash_screen')),
        );
        expect(splashScaffold.backgroundColor, WallyBrandPalette.light.paper);

        // Tap anywhere skips immediately to Slide 01
        await tester.tap(
          find.byKey(const ValueKey('onboarding_splash_screen')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('onboarding_welcome_screen')),
          findsOneWidget,
        );
        expect(find.text('Your MoMo,\nsorted'), findsOneWidget);
        expect(find.byType(PageView), findsOneWidget);

        // Skip leads to Disclosure
        await tester.tap(
          find.byKey(const ValueKey('welcome_skip_button')).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('onboarding_disclosure_screen')),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Next walks the five slides, Back steps back, and the last one opens the disclosure',
      (tester) async {
        await pumpWallyApp(tester);
        final next = find.byKey(const ValueKey('welcome_next_button'));
        final semantics = tester.ensureSemantics();

        for (var step = 1; step < 5; step++) {
          expect(find.bySemanticsLabel('Step $step of 5'), findsOneWidget);
          expect(find.widgetWithText(FilledButton, 'Next'), findsOneWidget);
          await tester.tap(next);
          await tester.pumpAndSettle();
        }
        expect(find.bySemanticsLabel('Step 5 of 5'), findsOneWidget);
        expect(find.text('Move your money or send SMS'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('welcome_skip_button')).hitTestable(),
          findsNothing,
        );

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Step 4 of 5'), findsOneWidget);

        await tester.fling(
          find.byKey(const ValueKey('welcome_pages')),
          const Offset(-300, 0),
          1000,
        );
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Step 5 of 5'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Get started'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('onboarding_disclosure_screen')),
          findsOneWidget,
        );
        expect(find.textContaining("Wally can't send any"), findsOneWidget);
        semantics.dispose();

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'slides keep 12sp text on a 360x640 phone, move without animation, and start from the top',
      (tester) async {
        tester.view.physicalSize = const Size(720, 1280);
        tester.view.devicePixelRatio = 2.0;
        tester.view.padding = const FakeViewPadding(top: 48);
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearAllTestValues();
        });
        await pumpWallyApp(tester);
        // The reduced-motion splash holds on a timer, not on frames.
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        final next = find.byKey(const ValueKey('welcome_next_button'));
        final pages = find.byKey(const ValueKey('welcome_pages'));
        for (var slide = 2; slide <= 5; slide++) {
          await tester.ensureVisible(next);
          await tester.pump();
          await tester.tap(next);
          await tester.pump();
          await tester.pump();
          expect(
            find.text(slide == 5 ? 'Get started' : 'Next'),
            findsOneWidget,
          );
          expect(tester.widget<PageView>(pages).controller?.page, slide - 1);
          expect(tester.getTopLeft(pages).dy, 24);

          final texts = find.descendant(
            of: pages,
            matching: find.byType(RichText),
          );
          expect(texts, findsWidgets);
          for (final element in texts.evaluate()) {
            final text = element.widget as RichText;
            final style = (text.text as TextSpan).style;
            // Icons are glyphs too; only words have a floor.
            if (style?.fontFamily != 'Montserrat') continue;
            final box = element.renderObject! as RenderBox;
            final scale = box.getTransformTo(null).entry(0, 0);
            expect(
              text.textScaler.scale(style!.fontSize!) * scale,
              greaterThanOrEqualTo(12),
              reason: 'slide $slide x$scale: ${text.text.toPlainText()}',
            );
          }
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'budget step previews the daily amount and never suggests a part month',
      (tester) async {
        bridge.permissionGranted = true;
        bridge.inboxRecords = [
          InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleSms1,
            dateUtcMs: DateTime.utc(2026, 12, 13).millisecondsSinceEpoch,
          ),
        ];
        await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
        await db.appStateDao.setNotificationPermissionAsked(true);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              smsBridgeProvider.overrideWithValue(bridge),
              clockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 22)),
            ],
            child: const WallyApp(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Money out this month'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('onboarding_use_reference_button')),
          findsNothing,
        );
        final field = find.byKey(
          const ValueKey('onboarding_budget_amount_field'),
        );
        // (540 - 40 already spent) over the 10 days left.
        await tester.enterText(field, '540');
        await tester.pumpAndSettle();
        expect(
          find.text('About GH₵50.00 a day for the next 10 days'),
          findsOneWidget,
        );
        await tester.enterText(field, '40');
        await tester.pumpAndSettle();
        expect(
          find.text("You've already spent GH₵40.00 this cycle"),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'splash shows static final wordmark under reduced motion and transitions cleanly',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearAllTestValues);

        await pumpWallyApp(tester, settle: false);

        // Immediately renders every letter of the final "Wally" wordmark
        expect(find.text('W'), findsOneWidget);
        expect(find.text('a'), findsOneWidget);
        expect(find.text('y'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 450));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('onboarding_welcome_screen')),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'disclosure renders >=48dp action buttons and clear offline bullets',
      (tester) async {
        await openDisclosure(tester);

        expect(find.textContaining('MobileMoney'), findsOneWidget);
        expect(
          find.textContaining('Never reads personal messages'),
          findsOneWidget,
        );
        expect(find.textContaining('OTP'), findsOneWidget);
        expect(find.textContaining('leaves your phone'), findsOneWidget);

        final allowButton = find.widgetWithText(
          FilledButton,
          'Allow Wally to read MoMo messages',
        );
        final notNowButton = find.widgetWithText(TextButton, 'Not now');

        expect(allowButton, findsOneWidget);
        expect(notNowButton, findsOneWidget);
        expect(tester.getSize(allowButton).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(notNowButton).height, greaterThanOrEqualTo(48));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'tapping "Not now" sets denied + onboardingDone and lands on /ledger',
      (tester) async {
        await openDisclosure(tester);

        await tester.tap(find.text('Not now'));
        await tester.pumpAndSettle();

        final state = await db.appStateDao.getState();
        expect(state.smsPermissionState, SmsPermissionState.denied);
        expect(state.onboardingDone, isTrue);
        expect(find.text('Allow Wally to read MoMo messages'), findsNothing);
        expect(find.byKey(const ValueKey('today_screen')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'restricted permission routes to full-screen RestrictedSettingsScreen and auto-enters scanning on resume when granted',
      (tester) async {
        bridge.nextRequestOutcome = PermissionRequestOutcome.restricted;
        bridge.inboxRecords = const [
          InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleSms1,
            dateUtcMs: 1790000000000,
          ),
        ];

        await openDisclosure(tester);

        await tester.tap(find.text('Allow Wally to read MoMo messages'));
        await tester.pumpAndSettle();

        expect(find.byType(RestrictedSettingsScreen), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.text('Open App info'), findsWidgets);
        expect(find.textContaining('Allow restricted settings'), findsWidgets);
        expect(
          find.textContaining('Return here and tap Check again'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(FilledButton, 'Open App info'),
          findsOneWidget,
        );
        expect(find.widgetWithText(TextButton, 'Check again'), findsOneWidget);
        expect(
          find.widgetWithText(TextButton, 'Use manual entry instead'),
          findsOneWidget,
        );

        var state = await db.appStateDao.getState();
        expect(state.smsPermissionState, SmsPermissionState.restricted);
        expect(state.onboardingDone, isFalse);

        await tester.tap(find.text('Open App info').last);
        await tester.pump();
        expect(bridge.openAppSettingsCalls, 1);

        // Resume while still denied: must not re-loop openAppSettings.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(bridge.openAppSettingsCalls, 1);
        expect(find.byType(RestrictedSettingsScreen), findsOneWidget);

        // User grants permission in system settings and resumes.
        bridge.permissionGranted = true;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        state = await db.appStateDao.getState();
        expect(state.smsPermissionState, SmsPermissionState.granted);
        expect(find.text('1 transaction found'), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Continue'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'first scan emits "Reading your MoMo messages: 200 of 350", shows Deep Green payoff, and completes budget with single skip',
      (tester) async {
        bridge.nextRequestOutcome = PermissionRequestOutcome.granted;
        final gate = Completer<void>();
        bridge.secondPageGate = gate;

        final records = <InboxSmsRecord>[
          const InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleSms1,
            dateUtcMs: 1790000001000,
          ),
          const InboxSmsRecord(
            smsId: 2,
            address: 'MobileMoney',
            body: sampleSms2,
            dateUtcMs: 1790000002000,
          ),
          const InboxSmsRecord(
            smsId: 3,
            address: 'MobileMoney',
            body: 'MTN MoMo: unexpected system notice xyz 123',
            dateUtcMs: 1790000003000,
          ),
        ];
        for (var i = 4; i <= 350; i++) {
          records.add(
            InboxSmsRecord(
              smsId: i,
              address: 'MobileMoney',
              body: 'Your OTP is ${100000 + i}. Do not share.',
              dateUtcMs: 1790000000000 + i * 1000,
            ),
          );
        }
        bridge.inboxRecords = records;

        await openDisclosure(tester);

        await tester.tap(find.text('Allow Wally to read MoMo messages'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.text('Reading your MoMo messages: 200 of 350'),
          findsOneWidget,
        );

        gate.complete();
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('onboarding_payoff_screen')),
          findsOneWidget,
        );
        final payoffScaffold = tester.widget<Scaffold>(
          find.byKey(const ValueKey('onboarding_payoff_screen')),
        );
        expect(
          payoffScaffold.backgroundColor,
          WallyBrandPalette.light.deepGreen,
        );
        expect(find.text('All done'), findsOneWidget);
        expect(
          find.text('2 transactions found · 1 unrecognised'),
          findsOneWidget,
        );

        final cta = find.widgetWithText(FilledButton, 'Continue');
        expect(cta, findsOneWidget);
        expect(tester.getSize(cta).height, greaterThanOrEqualTo(48));

        await tester.tap(cta);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('onboarding_budget_screen')),
          findsOneWidget,
        );
        // Only one skip on 09 ("Skip for now"), no top-right "Skip"
        expect(find.text('Skip'), findsNothing);
        expect(find.text('Skip for now'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('onboarding_skip_budget_button')),
        );
        await tester.pumpAndSettle();

        final state = await db.appStateDao.getState();
        expect(state.onboardingDone, isTrue);
        expect(find.byKey(const ValueKey('today_screen')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'returning user with onboardingDone=true skips splash/disclosure and detects revoked permission on launch',
      (tester) async {
        await db.appStateDao.setOnboardingDone(true);
        await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
        bridge.permissionGranted = false;

        await pumpWallyApp(tester);

        expect(find.byKey(const ValueKey('today_screen')), findsOneWidget);
        expect(find.text('Allow Wally to read MoMo messages'), findsNothing);

        final state = await db.appStateDao.getState();
        expect(state.smsPermissionState, SmsPermissionState.revoked);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'restricted "Use manual entry instead" sets denied + onboardingDone and lands on /ledger',
      (tester) async {
        bridge.nextRequestOutcome = PermissionRequestOutcome.restricted;

        await openDisclosure(tester);
        await tester.tap(find.text('Allow Wally to read MoMo messages'));
        await tester.pumpAndSettle();

        expect(find.byType(RestrictedSettingsScreen), findsOneWidget);
        await tester.tap(find.text('Use manual entry instead'));
        await tester.pumpAndSettle();

        final state = await db.appStateDao.getState();
        expect(state.smsPermissionState, SmsPermissionState.denied);
        expect(state.onboardingDone, isTrue);
        expect(find.byKey(const ValueKey('today_screen')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'onboarding screens render cleanly at 2.0x text scale on 360dp without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360 * 2, 640 * 2);
        tester.view.devicePixelRatio = 2.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        await pumpWallyApp(tester);
        expect(find.text('Your MoMo,\nsorted'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // At 2x text the welcome scrolls; the action sits below the wall.
        final getStarted = find.byKey(const ValueKey('welcome_skip_button'));
        await tester.ensureVisible(getStarted);
        await tester.pumpAndSettle();
        await tester.tap(getStarted);
        await tester.pumpAndSettle();

        expect(find.text('Allow Wally to read MoMo messages'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'RestrictedSettingsScreen "Check again" re-prompts when checkPermission() is false and enters scanning when granted',
      (tester) async {
        bridge.nextRequestOutcome = PermissionRequestOutcome.restricted;
        bridge.inboxRecords = const [
          InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleSms1,
            dateUtcMs: 1790000000000,
          ),
        ];

        await openDisclosure(tester);
        await tester.tap(find.text('Allow Wally to read MoMo messages'));
        await tester.pumpAndSettle();

        expect(find.byType(RestrictedSettingsScreen), findsOneWidget);
        expect(bridge.requestPermissionCalls, 1);

        // User enabled "Allow restricted settings" in App info, which unlocks
        // the OS permission dialog while checkPermission() is still false.
        bridge.permissionGranted = false;
        bridge.nextRequestOutcome = PermissionRequestOutcome.granted;

        await tester.tap(find.text('Check again'));
        await tester.pumpAndSettle();

        expect(bridge.checkPermissionCalls, greaterThanOrEqualTo(1));
        expect(bridge.requestPermissionCalls, 2);
        final state = await db.appStateDao.getState();
        expect(state.smsPermissionState, SmsPermissionState.granted);
        expect(find.text('1 transaction found'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    Future<void> scanInbox(WidgetTester tester, List<String> bodies) async {
      bridge.nextRequestOutcome = PermissionRequestOutcome.granted;
      bridge.inboxRecords = [
        for (final (i, body) in bodies.indexed)
          InboxSmsRecord(
            smsId: i + 1,
            address: 'MobileMoney',
            body: body,
            dateUtcMs: 1790000000000 + i,
          ),
      ];
      await openDisclosure(tester);
      await tester.tap(find.text('Allow Wally to read MoMo messages'));
      await tester.pumpAndSettle();
    }

    testWidgets('a scan with no MoMo messages says so and can run again', (
      tester,
    ) async {
      await scanInbox(tester, const []);

      expect(find.text('No MoMo messages found'), findsOneWidget);
      expect(find.text('All done'), findsNothing);
      expect(find.text('0 transactions found'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Continue'), findsOneWidget);

      bridge.inboxRecords = const [
        InboxSmsRecord(
          smsId: 1,
          address: 'MobileMoney',
          body: sampleSms1,
          dateUtcMs: 1790000000000,
        ),
      ];
      await tester.tap(find.text('Scan again'));
      await tester.pumpAndSettle();
      expect(find.text('All done'), findsOneWidget);
      expect(find.text('1 transaction found'), findsOneWidget);
      expect(find.text('Scan again'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('a scan that only finds OTPs says there are no payments', (
      tester,
    ) async {
      await scanInbox(tester, const ['Your OTP is 100004. Do not share.']);
      expect(find.text('No MoMo payments found'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('a scan that reads nothing points to Unrecognised', (
      tester,
    ) async {
      await scanInbox(tester, const [
        'MTN MoMo: unexpected system notice xyz 123',
      ]);
      expect(find.text('No payments read yet'), findsOneWidget);
      expect(find.textContaining('could not read 1 message.'), findsOneWidget);
      expect(find.textContaining('Unrecognised'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets(
      'FirstScanScreen shows recovery UI instead of 0 of 0 progress when runFirstScan() returns null',
      (tester) async {
        bridge.permissionGranted = false;
        final router = GoRouter(
          initialLocation: '/onboarding/scanning',
          routes: [
            GoRoute(
              path: '/onboarding/scanning',
              builder: (_, _) => const FirstScanScreen(),
            ),
            GoRoute(path: '/today', builder: (_, _) => const TodayScreen()),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              smsBridgeProvider.overrideWithValue(bridge),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Reading your MoMo messages: 0 of 0'), findsNothing);
        expect(find.text('Could not finish reading messages'), findsOneWidget);
        expect(find.textContaining('SMS permission is off'), findsOneWidget);
        expect(
          find.widgetWithText(FilledButton, 'Try scan again'),
          findsOneWidget,
        );

        final manualButton = find.widgetWithText(
          TextButton,
          'Use manual entry instead',
        );
        expect(manualButton, findsOneWidget);
        await tester.tap(manualButton);
        await tester.pumpAndSettle();

        final state = await db.appStateDao.getState();
        expect(state.onboardingDone, isTrue);
        expect(find.byKey(const ValueKey('today_screen')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'FirstScanScreen shows real outflow payoff and single-question budget uses reference chip',
      (tester) async {
        final fixedNow = DateTime.utc(2026, 12, 22, 12, 0);
        bridge.nextRequestOutcome = PermissionRequestOutcome.granted;
        bridge.inboxRecords = [
          InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleSms1,
            dateUtcMs: DateTime.utc(2026, 11, 20, 12).millisecondsSinceEpoch,
          ),
        ];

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

        await tester.tap(find.byKey(const ValueKey('welcome_skip_button')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Allow Wally to read MoMo messages'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('first_scan_payoff_block')),
          findsOneWidget,
        );
        expect(find.text('Money out last month'), findsOneWidget);
        expect(find.text('GH₵40'), findsOneWidget);
        expect(find.text('1 transaction found'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('onboarding_budget_screen')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('onboarding_cycle_day_field')),
          findsNothing,
        );
        expect(find.text('Same as last month: GH₵40.00'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('onboarding_use_reference_button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Save GH₵40.00 budget'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('onboarding_save_budget_button')),
        );
        await tester.pumpAndSettle();

        final plan = await db.budgetPlanDao.getPlan();
        expect(plan.budgetPesewas, 4000);
        expect(plan.cycleStartDay, 1);
        expect(find.byKey(const ValueKey('today_screen')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'splash drops overlay and switches Card 3 to paper after 2550ms with light status bar icons',
      (tester) async {
        await pumpWallyApp(tester, settle: false);

        // Before green reveal: dark status bar icons, Deep Green Card 3
        var region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.ancestor(
            of: find.byKey(const ValueKey('onboarding_splash_screen')),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          ),
        );
        expect(region.value.statusBarIconBrightness, Brightness.dark);

        // Advance past 2550ms (to ~2650ms)
        await tester.pump(const Duration(milliseconds: 2600));
        expect(find.byType(WallyCard3Overlay), findsNothing);
        final mark = tester.widget<WallyMascotMark>(
          find.byType(WallyMascotMark),
        );
        expect(mark.card3Variant, WallyCard3Variant.paper);

        region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.ancestor(
            of: find.byKey(const ValueKey('onboarding_splash_screen')),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          ),
        );
        expect(region.value.statusBarIconBrightness, Brightness.light);

        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'welcome keeps dark status icons, hides the card wall from TalkBack, and survives a drag',
      (tester) async {
        await pumpWallyApp(tester);

        final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.ancestor(
            of: find.byKey(const ValueKey('onboarding_welcome_screen')),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          ),
        );
        expect(region.value.statusBarIconBrightness, Brightness.dark);

        final semantics = tester.ensureSemantics();
        expect(find.bySemanticsLabel('Waakye'), findsNothing);
        semantics.dispose();

        await tester.dragFrom(const Offset(200, 200), const Offset(60, 40));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('welcome_skip_button')),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'FirstScanScreen shows Checking copy instead of 0 of 0 and uses light status bar on payoff',
      (tester) async {
        bridge.nextRequestOutcome = PermissionRequestOutcome.granted;
        final cursorGate = Completer<void>();
        bridge.openCursorGate = cursorGate;
        bridge.inboxRecords = const [
          InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleSms1,
            dateUtcMs: 1790000000000,
          ),
        ];

        await openDisclosure(tester);
        await tester.tap(find.text('Allow Wally to read MoMo messages'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        expect(find.text('Checking your MoMo messages...'), findsOneWidget);
        expect(find.textContaining('0 of 0'), findsNothing);

        cursorGate.complete();
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('onboarding_payoff_screen')),
          findsOneWidget,
        );
        final payoffRegion = tester
            .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
              find.ancestor(
                of: find.byKey(const ValueKey('onboarding_payoff_screen')),
                matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
              ),
            );
        expect(payoffRegion.value.statusBarIconBrightness, Brightness.light);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'asks notification permission once after SMS grant when off and never re-asks on Not now',
      (tester) async {
        bridge.nextRequestOutcome = PermissionRequestOutcome.granted;
        bridge.notificationPermissionGranted = false;
        bridge.nextNotificationPermissionResult = false;
        bridge.inboxRecords = const [
          InboxSmsRecord(
            smsId: 1,
            address: 'MobileMoney',
            body: sampleSms1,
            dateUtcMs: 1790000000000,
          ),
        ];

        await openDisclosure(tester);
        await tester.tap(find.text('Allow Wally to read MoMo messages'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('onboarding_notifications_screen')),
          findsOneWidget,
        );
        expect(
          find.text('Get a nudge when a send needs sorting'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('onboarding_notifications_allow_button')),
        );
        await tester.pumpAndSettle();

        expect(bridge.requestNotificationPermissionCalls, 1);
        final state = await db.appStateDao.getState();
        expect(state.notificationPermissionAsked, isTrue);
        expect(find.text('1 transaction found'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'notification prompt Not now skips runtime request and fits 2.0x text scale on 360dp',
      (tester) async {
        tester.view.physicalSize = const Size(360 * 2, 640 * 2);
        tester.view.devicePixelRatio = 2.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
        bridge.notificationPermissionGranted = false;

        await pumpWallyApp(tester);
        expect(
          find.byKey(const ValueKey('onboarding_notifications_screen')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.byKey(const ValueKey('onboarding_notifications_skip_button')),
        );
        await tester.pumpAndSettle();

        expect(bridge.requestNotificationPermissionCalls, 0);
        expect(
          (await db.appStateDao.getState()).notificationPermissionAsked,
          isTrue,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  });
}
