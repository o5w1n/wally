// HCI contract `[check]` rules (docs/hci-contract.md, GOV-2).
//
// Each screen named in A11Y-5 is pumped on a 360x780dp phone in both themes
// and checked against the rule IDs cited in the test names. Undo (REV-1/2) is
// covered in sort_service_test.dart and activity_and_sort_test.dart, and the
// Delete-all confirmation copy (REV-3) in m5_release_features_test.dart.

import 'package:drift/drift.dart' show Value;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/app.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/shell/wally_dock.dart';
import 'package:wally_mobile/ui/quick_log/amount_input_formatter.dart';
import 'package:wally_mobile/ui/shared/loading_skeleton.dart';
import 'package:wally_mobile/ui/theme/category_colors.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';

final _fixedNow = DateTime.utc(2026, 12, 22, 12, 0);

/// A screen from A11Y-5, reached from a freshly pumped app.
class _Screen {
  const _Screen(
    this.name,
    this.open, {
    this.onboarding = _Onboarding.done,
    this.sheet,
  });

  final String name;
  final Future<void> Function(WidgetTester tester) open;
  final _Onboarding onboarding;

  /// Finder for the modal sheet when the screen is a bottom sheet (CON-3).
  final Finder Function()? sheet;
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  // At 200% text, Today's badges sit below the fold.
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .hitTestable()
          .first,
    );
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Where the seeded user is in onboarding.
enum _Onboarding { notStarted, restricted, permissionGranted, done }

final _screens = <_Screen>[
  _Screen(
    'Onboarding welcome',
    (_) async {},
    onboarding: _Onboarding.notStarted,
  ),
  for (var slide = 2; slide <= 5; slide++)
    _Screen('Onboarding welcome $slide', (t) async {
      for (var i = 1; i < slide; i++) {
        await _tapKey(t, 'welcome_next_button');
      }
    }, onboarding: _Onboarding.notStarted),
  _Screen(
    'Onboarding disclosure',
    (t) => _tapKey(t, 'welcome_skip_button'),
    onboarding: _Onboarding.notStarted,
  ),
  _Screen(
    'Onboarding restricted',
    (_) async {},
    onboarding: _Onboarding.restricted,
  ),
  _Screen('Onboarding payoff', (t) async {
    // The first scan runs on real async IO before Continue appears.
    final next = find.text('Continue');
    for (var i = 0; i < 100 && next.evaluate().isEmpty; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump();
    }
  }, onboarding: _Onboarding.permissionGranted),
  _Screen('Onboarding budget', (t) async {
    // The first scan runs on real async IO before Continue appears.
    final next = find.text('Continue');
    for (var i = 0; i < 100 && next.evaluate().isEmpty; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await t.pump();
    }
    await t.tap(next);
    await t.pumpAndSettle();
  }, onboarding: _Onboarding.permissionGranted),
  _Screen('Today', (_) async {}),
  _Screen('Spending by category', (t) => _tapKey(t, 'today_momo_balance_row')),
  _Screen('Activity', (t) => _tapKey(t, 'nav_activity')),
  _Screen('Activity / To Sort', (t) => _tapKey(t, 'today_to_sort_badge')),
  _Screen(
    'Activity / Unrecognised',
    (t) => _tapKey(t, 'today_unrecognised_badge'),
  ),
  _Screen(
    'Quick-log',
    (t) => _tapKey(t, 'nav_quick_log'),
    sheet: () => find.byType(BottomSheet),
  ),
  _Screen('Quick-log manual entry', (t) async {
    await _tapKey(t, 'nav_quick_log');
    await _tapKey(t, 'quick_log_mode_toggle');
  }, sheet: () => find.byType(BottomSheet)),
  _Screen('Sort sheet', (t) async {
    await _tapKey(t, 'today_to_sort_badge');
    await _tapKey(t, 'txn_row_sort-1');
  }, sheet: () => find.byType(BottomSheet)),
  _Screen('Settings', (t) => _tapKey(t, 'nav_settings')),
];

Future<void> _seed(WallyDatabase db, {required _Onboarding onboarding}) async {
  await db.seedDefaults();
  if (onboarding == _Onboarding.notStarted) return;
  if (onboarding == _Onboarding.restricted) {
    await db.appStateDao.setSmsPermissionState(SmsPermissionState.restricted);
    return;
  }
  await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
  if (onboarding == _Onboarding.permissionGranted) return;
  await db.appStateDao.setOnboardingDone(true);
  await db.budgetPlanDao.updatePlan(cycleStartDay: 1, budgetPesewas: 150000);

  final ts = _fixedNow.millisecondsSinceEpoch;
  Future<void> txn(
    String id, {
    required Direction direction,
    required int amount,
    required String category,
    TransactionType? type,
    String? counterparty,
    int fee = 0,
    int offsetMs = 0,
  }) {
    return db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: id,
        provider: type == null ? 'MANUAL' : 'MTN_MOMO',
        dedupKey: 'test|$id',
        type: Value(type),
        direction: direction,
        amountPesewas: amount,
        feePesewas: Value(fee),
        counterpartyName: Value(counterparty),
        occurredAt: ts - offsetMs,
        categoryId: category,
        source: type == null ? TxnSource.manual : TxnSource.smsBackfill,
        createdAt: ts - offsetMs,
        updatedAt: ts - offsetMs,
      ),
    );
  }

  await txn(
    'sort-1',
    direction: Direction.outflow,
    amount: 4500,
    type: TransactionType.transferOut,
    counterparty: 'AMA MENSAH',
    fee: 50,
    category: DefaultCategoryIds.notSortedYet,
  );
  await txn(
    'food-1',
    direction: Direction.outflow,
    amount: 1250,
    category: DefaultCategoryIds.foodMarket,
    offsetMs: 3600000,
  );
  await txn(
    'in-1',
    direction: Direction.inflow,
    amount: 125050,
    type: TransactionType.transferIn,
    counterparty: 'KOFI BOATENG',
    category: DefaultCategoryIds.income,
    offsetMs: 86400000,
  );
  await db.rawMessageDao.insertRaw(
    RawMessagesCompanion.insert(
      id: 'raw-1',
      sender: 'MobileMoney',
      body: 'Unrecognised redacted sample GHS 12.00.',
      bodyHash: 'hash-raw-1',
      receivedAt: ts,
      parseStatus: ParseStatus.unrecognised,
      parserVersion: 2,
    ),
  );
}

void main() {
  late WallyDatabase db;

  setUp(() {
    db = WallyDatabase.inMemory();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    _Screen screen, {
    String themeMode = 'light',
    double textScale = 1.0,
    bool reduceMotion = false,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    if (reduceMotion) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
    }
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
    });

    await _seed(db, onboarding: screen.onboarding);
    await db.appStateDao.setThemeMode(themeMode);

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          smsBridgeProvider.overrideWithValue(FakeSmsBridge()),
          clockProvider.overrideWithValue(() => _fixedNow),
        ],
        child: const WallyApp(),
      ),
    );
    await tester.pumpAndSettle();
    await screen.open(tester);
  }

  for (final screen in _screens) {
    for (final themeMode in ['light', 'dark']) {
      testWidgets(
        '${screen.name} ($themeMode): A11Y-2 touch targets, A11Y-3 contrast, '
        'labelled controls',
        (tester) async {
          final handle = tester.ensureSemantics();
          await pumpScreen(tester, screen, themeMode: themeMode);
          final contrast = _ContrastClearOfDock();
          await _atEveryScrollStep(tester, screen, () async {
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(contrast));
          });
          expect(
            contrast.neverClear,
            isEmpty,
            reason: 'text that cannot be scrolled out from under the dock',
          );
          handle.dispose();
        },
      );
    }

    testWidgets('${screen.name}: A11Y-1 type floors and CON-1 tabular money', (
      tester,
    ) async {
      await pumpScreen(tester, screen);
      final problems = <String>{};
      await _atEveryScrollStep(tester, screen, () async {
        for (final paragraph in _visibleParagraphs(tester)) {
          _checkSpans(paragraph.text, null, problems);
        }
        for (final field in tester.widgetList<EditableText>(
          find.byType(EditableText),
        )) {
          final size = field.style.fontSize ?? 14;
          if (size < 16) problems.add('input text ${size}sp < 16sp');
          final isAmount = field.keyboardType.decimal ?? false;
          final tabular =
              field.style.fontFeatures?.any((f) => f.feature == 'tnum') ??
              false;
          if (isAmount && !tabular) {
            problems.add('amount input without tabular figures');
          }
        }
      });
      expect(problems, isEmpty);
    });

    testWidgets(
      '${screen.name}: A11Y-5 renders at 200% text without overflow',
      (tester) async {
        await pumpScreen(tester, screen, textScale: 2.0);
        await _atEveryScrollStep(tester, screen, () async {
          expect(tester.takeException(), isNull);
        });
      },
    );

    testWidgets('${screen.name}: CON-3 one primary action', (tester) async {
      await pumpScreen(tester, screen);
      final primaries = <Element>{};
      await _atEveryScrollStep(tester, screen, () async {
        primaries.addAll(_primaryButtons(tester, screen));
      });
      expect(primaries.length, lessThanOrEqualTo(1));
    });
  }

  group('CON-4 / A11Y-3 semantic tokens', () {
    for (final (name, theme) in [
      ('light', WallyTheme.light()),
      ('dark', WallyTheme.dark()),
    ]) {
      test('$name text tokens meet 4.5:1 on every surface they sit on', () {
        final tokens = theme.extension<WallySemanticColors>()!;
        final surfaces = <String, Color>{
          'scaffold': theme.scaffoldBackgroundColor,
          'surface': theme.colorScheme.surface,
          'card': theme.cardTheme.color ?? theme.colorScheme.surface,
        };
        final failures = <String>[];
        void check(String label, Color fg, Color bg) {
          final ratio = _contrast(fg, bg);
          if (ratio < 4.5) {
            failures.add('$label ${ratio.toStringAsFixed(2)}:1');
          }
        }

        for (final entry in surfaces.entries) {
          check('positive/${entry.key}', tokens.positive, entry.value);
          check('negative/${entry.key}', tokens.negative, entry.value);
          check('warning/${entry.key}', tokens.warning, entry.value);
          check('mutedText/${entry.key}', tokens.mutedText, entry.value);
        }
        check(
          'onPositiveContainer',
          tokens.onPositiveContainer,
          tokens.positiveContainer,
        );
        check(
          'onNegativeContainer',
          tokens.onNegativeContainer,
          tokens.negativeContainer,
        );
        check(
          'onWarningContainer',
          tokens.onWarningContainer,
          tokens.warningContainer,
        );
        expect(failures, isEmpty);
      });

      test('$name brand palette pairs meet 4.5:1 contrast', () {
        final brand = theme.extension<WallyBrandPalette>()!;
        final failures = <String>[];
        void check(String label, Color fg, Color bg) {
          final ratio = _contrast(fg, bg);
          if (ratio < 4.5) {
            failures.add('$label ${ratio.toStringAsFixed(2)}:1');
          }
        }

        check('ink/surface', brand.ink, brand.surface);
        check('mutedInk/surface', brand.mutedInk, brand.surface);
        check(
          'onPrimaryFill/primaryFill',
          brand.onPrimaryFill,
          brand.primaryFill,
        );
        check('onGreenInk/deepGreen', brand.onGreenInk, brand.deepGreen);
        check('onGreenMuted/deepGreen', brand.onGreenMuted, brand.deepGreen);
        check('butter/deepGreen', brand.butter, brand.deepGreen);
        check('charcoal/butter', brand.charcoal, brand.butter);
        check('onButterMuted/butter', brand.onButterMuted, brand.butter);
        check('charcoal/blush', brand.charcoal, brand.blush);
        check('onBlushMuted/blush', brand.onBlushMuted, brand.blush);
        check('ink/stepBadgeBg', brand.ink, brand.stepBadgeBg);
        check('mutedInk/stepBadgeBg', brand.mutedInk, brand.stepBadgeBg);
        check('ink/raisedSurface', brand.ink, brand.raisedSurface);
        check('mutedInk/raisedSurface', brand.mutedInk, brand.raisedSurface);
        check('primaryFill/page', brand.primaryFill, brand.page);
        check(
          'primaryFill/raisedSurface',
          brand.primaryFill,
          brand.raisedSurface,
        );
        check('onAccentFill/accentFill', brand.onAccentFill, brand.accentFill);
        check('accent/raisedSurface', brand.accent, brand.raisedSurface);
        expect(failures, isEmpty);
      });

      test('$name accent and control outlines meet 3:1 on page and card', () {
        final brand = theme.extension<WallyBrandPalette>()!;
        for (final surface in [brand.page, brand.raisedSurface]) {
          expect(_contrast(brand.accent, surface), greaterThanOrEqualTo(3));
          // A11Y-3 covers icons and borders. In light mode the bright fill is
          // neither (2.4:1 on white): its glyph or label is what has to be
          // seen, and that is held to 4.5:1 on the fill above.
          if (theme.brightness == Brightness.dark) {
            expect(
              _contrast(brand.accentFill, surface),
              greaterThanOrEqualTo(3),
            );
          }
          expect(
            _contrast(brand.subtleBorder, surface),
            greaterThanOrEqualTo(3),
          );
        }
      });

      test('$name default categories are each drawn in their own colour', () {
        final fills = {
          for (final seed in defaultCategorySeeds)
            CategoryColors.resolveFill(seed.colorHex.value, theme.brightness),
        };
        expect(fills, hasLength(defaultCategorySeeds.length));
      });

      test('$name category icons meet 3:1 on their row tint', () {
        final card = theme.cardTheme.color ?? theme.colorScheme.surface;
        final failures = <String>[];
        for (final seed in defaultCategorySeeds) {
          final raw = CategoryColors.resolveFill(
            seed.colorHex.value,
            theme.brightness,
          );
          final tint = Color.alphaBlend(raw.withValues(alpha: 0.14), card);
          final icon = legibleIconColor(raw, card, theme.brightness);
          final ratio = _contrast(icon, tint);
          if (ratio < 3) {
            failures.add(
              '${seed.name.value} ${seed.colorHex.value} '
              '${ratio.toStringAsFixed(2)}:1',
            );
          }
        }
        expect(failures, isEmpty);
      });
    }
  });

  testWidgets('A11Y-7 Today hero card reads as one phrase in cedis', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, const _Screen('Today', _noop));
    expect(
      find.bySemanticsLabel(RegExp(r'^Safe-to-Spend today[\s\S]*\d cedis')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Safe-to-Spend today[\s\S]*GH₵')),
      findsNothing,
    );
    handle.dispose();
  });

  testWidgets(
    'A11Y-4 reduced motion: loaded content replaces the skeleton with no crossfade',
    (tester) async {
      Widget gate({required bool isLoading}) => MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: WallyLoadGate(
            isLoading: isLoading,
            skeleton: const WallyListSkeleton(),
            child: const Text('Loaded'),
          ),
        ),
      );
      await tester.pumpWidget(gate(isLoading: true));
      expect(find.byKey(const ValueKey('wally_list_skeleton')), findsOneWidget);

      await tester.pumpWidget(gate(isLoading: false));
      await tester.pump();
      expect(find.byKey(const ValueKey('wally_list_skeleton')), findsNothing);
      expect(find.text('Loaded'), findsOneWidget);
    },
  );

  testWidgets(
    'A11Y-4 reduced motion: badge jump to a tab lands without animating',
    (tester) async {
      await pumpScreen(
        tester,
        const _Screen('Activity', _noop),
        reduceMotion: true,
      );
      await tester.tap(find.byKey(const ValueKey('nav_activity')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('nav_today')));
      await tester.pumpAndSettle();

      // Scroll first, then a raw tap: settling after the tap would hide
      // the very animation this test guards against.
      final badge = find.byKey(const ValueKey('today_unrecognised_badge'));
      await tester.ensureVisible(badge);
      await tester.pumpAndSettle();
      await tester.tap(badge);
      await tester.pump();
      await tester.pump();
      final controller =
          DefaultTabController.maybeOf(tester.element(find.byType(TabBar))) ??
          tester.widget<TabBar>(find.byType(TabBar)).controller!;
      expect(controller.indexIsChanging, isFalse);
      expect(controller.index, 2);
    },
  );

  testWidgets('A11Y-7 transaction rows read as one phrase', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, const _Screen('Activity', _openActivity));
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Sent to Ama Mensah, 45 cedis, To sort, '),
      ),
      findsWidgets,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Received from Kofi Boateng, 1,250 cedis 50 pesewas, '),
      ),
      findsWidgets,
    );
    handle.dispose();
  });

  testWidgets(
    'FB-4 a filter with no matches offers one action that clears it',
    (tester) async {
      await pumpScreen(tester, const _Screen('Activity', _openActivity));
      await tester.tap(find.byKey(const ValueKey('activity_search_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('activity_search_field')),
        'no such payee',
      );
      await tester.pumpAndSettle();
      expect(find.text('No transactions match your filter'), findsOneWidget);

      await _tapKey(tester, 'activity_clear_filters');
      expect(find.text('No transactions match your filter'), findsNothing);
      expect(find.byKey(const ValueKey('txn_row_food-1')), findsOneWidget);
    },
  );

  test(
    'ERR-1 amount fields accept digits and one "." with at most 2 decimals',
    () {
      final formatter = AmountInputFormatter();
      String type(String text) => formatter
          .formatEditUpdate(
            TextEditingValue.empty,
            TextEditingValue(
              text: text,
              selection: TextSelection.collapsed(offset: text.length),
            ),
          )
          .text;

      expect(type('12'), '12');
      expect(type('12.5'), '12.5');
      expect(type('12.50'), '12.50');
      expect(type('12.505'), '');
      expect(type('1.2.3'), '');
      expect(type('12a'), '');
      expect(type('-5'), '');
    },
  );

  testWidgets(
    'ERR-3 export failure shows a plain message, not platform error text',
    (tester) async {
      final bridge = FakeSmsBridge()
        ..shareFileError = PlatformException(
          code: 'SHARE_UNAVAILABLE',
          message: 'No app available to share file.',
        );
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await _seed(db, onboarding: _Onboarding.done);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            smsBridgeProvider.overrideWithValue(bridge),
            clockProvider.overrideWithValue(() => _fixedNow),
          ],
          child: const WallyApp(),
        ),
      );
      await tester.pumpAndSettle();
      await _tapKey(tester, 'nav_settings');
      final exportTile = find.byKey(const ValueKey('settings_export_tile'));
      await tester.scrollUntilVisible(exportTile, 200);
      await tester.ensureVisible(exportTile);
      await tester.pumpAndSettle();
      await tester.tap(exportTile);
      await tester.pumpAndSettle();
      final csvTile = find.byKey(const ValueKey('settings_export_csv_tile'));
      await tester.tap(csvTile);
      for (var i = 0; i < 60 && find.byType(SnackBar).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(
        find.text('Could not export your ledger. Try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('PlatformException'), findsNothing);
      expect(find.textContaining('SHARE_UNAVAILABLE'), findsNothing);
    },
  );
}

Future<void> _noop(WidgetTester tester) async {}

Future<void> _openActivity(WidgetTester tester) =>
    _tapKey(tester, 'nav_activity');

/// Paragraphs painted inside the visible viewport.
Iterable<RenderParagraph> _visibleParagraphs(WidgetTester tester) sync* {
  final screen = Offset.zero & tester.view.physicalSize / 3.0;
  for (final element in find.byType(RichText).hitTestable().evaluate()) {
    final render = element.renderObject;
    if (render is! RenderParagraph || !render.hasSize) continue;
    final rect = render.localToGlobal(Offset.zero) & render.size;
    if (!screen.overlaps(rect)) continue;
    yield render;
  }
}

/// A11Y-1 allows 12sp only for timestamps and badge counts; everything else
/// is a label, chip or metadata at 14sp or more. The 16sp body-text tier
/// needs a human to tell body copy from labels, so it stays a design-review
/// item; inputs are held to 16sp in the tests above.
final _twelveSpAllowed = RegExp(
  r'^\d+$|\b(today|yesterday) at\b|\bas of\b|\d{1,2} [A-Z][a-z]{2} at\b',
);

void _checkSpans(InlineSpan span, TextStyle? inherited, Set<String> out) {
  final style = inherited?.merge(span.style) ?? span.style;
  if (span is TextSpan) {
    final text = span.text ?? '';
    final size = style?.fontSize;
    if (text.trim().isNotEmpty && size != null) {
      final floor = _twelveSpAllowed.hasMatch(text) ? 12 : 14;
      if (size < floor) out.add('"$text" ${size}sp < ${floor}sp');
    }
    final hasTabular =
        style?.fontFeatures?.any((f) => f.feature == 'tnum') ?? false;
    if (RegExp(r'GH₵\s?[\d•]').hasMatch(text) && !hasTabular) {
      out.add('"$text" money without tabular figures');
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      _checkSpans(child, style, out);
    }
  }
}

/// Runs [check] at every scroll position of the screen's main vertical list:
/// lazy lists only build what is near the viewport, so one look at the top
/// misses the rest of the screen.
Future<void> _atEveryScrollStep(
  WidgetTester tester,
  _Screen screen,
  Future<void> Function() check,
) async {
  for (var step = 0; step < 40; step++) {
    await check();
    final scrollable = _mainScrollable(screen);
    if (scrollable == null) return;
    final position = tester.state<ScrollableState>(scrollable).position;
    if (position.extentAfter <= 0) return;
    await tester.drag(scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  fail('${screen.name} did not reach the end of its scroll view');
}

/// The text contrast guideline, minus text part-hidden by the floating dock or
/// its + at the current scroll step: there it would measure their colours, not
/// the text's. Such text has to be checked in the clear at another step instead.
class _ContrastClearOfDock extends MinimumTextContrastGuideline {
  /// The dock's edge around its buttons.
  static const double _dockPadding = 8;

  final _covered = <String>{};
  final _checked = <String>{};

  Set<String> get neverClear => _covered.difference(_checked);

  @override
  bool shouldSkipNode(SemanticsData data) {
    if (super.shouldSkipNode(data)) return true;
    final text = data.label.isEmpty ? data.value : data.label;
    final dock = find.byType(WallyDock);
    final inDock = find
        .descendant(of: dock, matching: find.text(text))
        .evaluate()
        .toSet();
    final shown = find
        .text(text)
        .hitTestable()
        .evaluate()
        .where((e) => !inDock.contains(e));
    if (shown.isEmpty) return false;
    final floating = [
      for (final key in [
        'nav_today',
        'nav_activity',
        'nav_spending',
        'nav_settings',
        'nav_quick_log',
      ])
        ...find.byKey(ValueKey(key)).hitTestable().evaluate(),
    ].map((e) => _globalRect(e).inflate(_dockPadding));
    final isCovered = shown.any(
      (e) => floating.any(_globalRect(e).overlaps),
    );
    (isCovered ? _covered : _checked).add(text);
    return isCovered;
  }

  static Rect _globalRect(Element element) {
    // Through the transform, because the tab labels are drawn scaled down.
    final box = element.renderObject! as RenderBox;
    return MatrixUtils.transformRect(box.getTransformTo(null), box.paintBounds);
  }
}

Finder? _mainScrollable(_Screen screen) {
  final scope = screen.sheet?.call();
  final scrollables = scope == null
      ? find.byType(Scrollable)
      : find.descendant(of: scope, matching: find.byType(Scrollable));
  Element? best;
  var bestHeight = 0.0;
  for (final element in scrollables.hitTestable().evaluate()) {
    final state = (element as StatefulElement).state as ScrollableState;
    if (state.position.axis != Axis.vertical) continue;
    final height = state.position.viewportDimension;
    if (height > bestHeight) {
      best = element;
      bestHeight = height;
    }
  }
  final found = best;
  return found == null ? null : find.byElementPredicate((e) => e == found);
}

/// Visible filled buttons styled in the primary colour (CON-3). Reads the
/// enabled-state colour from the style so a disabled primary still counts.
Iterable<Element> _primaryButtons(WidgetTester tester, _Screen screen) sync* {
  final scope = screen.sheet?.call();
  final buttons = find.byWidgetPredicate((w) => w is FilledButton);
  final inScope = scope == null
      ? buttons
      : find.descendant(of: scope, matching: buttons);
  for (final element in inScope.hitTestable().evaluate()) {
    final button = element.widget as FilledButton;
    final primary = Theme.of(element).colorScheme.primary;
    final background =
        button.style?.backgroundColor?.resolve(const <WidgetState>{}) ??
        button
            .defaultStyleOf(element)
            .backgroundColor
            ?.resolve(const <WidgetState>{});
    if (background == primary) yield element;
  }
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
