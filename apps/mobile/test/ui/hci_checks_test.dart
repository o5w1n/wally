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
import 'package:wally_mobile/ui/quick_log/amount_input_formatter.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/fake_sms_bridge.dart';

final _fixedNow = DateTime.utc(2026, 12, 22, 12, 0);

/// A screen from A11Y-5, reached from a freshly pumped app.
class _Screen {
  const _Screen(this.name, this.open, {this.onboarded = true, this.sheet});

  final String name;
  final Future<void> Function(WidgetTester tester) open;
  final bool onboarded;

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
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}

final _screens = <_Screen>[
  _Screen('Onboarding', (_) async {}, onboarded: false),
  _Screen('Today', (_) async {}),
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
  _Screen(
    'Sort sheet',
    (t) async {
      await _tapKey(t, 'today_to_sort_badge');
      await _tapKey(t, 'txn_row_sort-1');
    },
    sheet: () => find.byType(BottomSheet),
  ),
  _Screen('Settings', (t) => _tapKey(t, 'nav_settings')),
];

Future<void> _seed(WallyDatabase db, {required bool onboarded}) async {
  await db.seedDefaults();
  if (!onboarded) return;
  await db.appStateDao.setOnboardingDone(true);
  await db.appStateDao.setSmsPermissionState(SmsPermissionState.granted);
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

    await _seed(db, onboarded: screen.onboarded);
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
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        },
      );
    }

    testWidgets(
      '${screen.name}: A11Y-1 type floors and CON-1 tabular money',
      (tester) async {
        await pumpScreen(tester, screen);
        final problems = <String>[];
        for (final paragraph in _visibleParagraphs(tester)) {
          _checkSpans(paragraph.text, null, problems);
        }
        for (final field in tester.widgetList<EditableText>(
          find.byType(EditableText),
        )) {
          final size = field.style.fontSize ?? 14;
          if (size < 16) {
            problems.add('input text ${size}sp < 16sp');
          }
        }
        expect(problems, isEmpty);
      },
    );

    testWidgets('${screen.name}: A11Y-5 renders at 200% text without overflow',
        (tester) async {
      await pumpScreen(tester, screen, textScale: 2.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('${screen.name}: CON-3 one primary action', (tester) async {
      await pumpScreen(tester, screen);
      final scope = screen.sheet?.call();
      final buttons = find.byWidgetPredicate((w) => w is FilledButton);
      final inScope = scope == null
          ? buttons
          : find.descendant(of: scope, matching: buttons);
      final primary = Theme.of(
        tester.element(find.byType(Scaffold).first),
      ).colorScheme.primary;
      var primaryCount = 0;
      for (final element in inScope.hitTestable().evaluate()) {
        final material = tester.widget<Material>(
          find
              .descendant(
                of: find.byWidget(element.widget),
                matching: find.byType(Material),
              )
              .first,
        );
        if (material.color == primary) primaryCount++;
      }
      expect(primaryCount, lessThanOrEqualTo(1));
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
    }
  });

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

      await tester.tap(find.byKey(const ValueKey('today_unrecognised_badge')));
      await tester.pump();
      await tester.pump();
      final controller = DefaultTabController.maybeOf(
            tester.element(find.byType(TabBar)),
          ) ??
          tester.widget<TabBar>(find.byType(TabBar)).controller!;
      expect(controller.indexIsChanging, isFalse);
      expect(controller.index, 2);
    },
  );

  testWidgets(
    'A11Y-7 transaction rows read as one phrase',
    (tester) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester, const _Screen('Activity', _openActivity));
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Sent to AMA MENSAH, 45 cedis, fee 50 pesewas, Not Sorted Yet, '),
        ),
        findsWidgets,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Received from KOFI BOATENG, 1,250 cedis 50 pesewas, '),
        ),
        findsWidgets,
      );
      handle.dispose();
    },
  );

  testWidgets(
    'FB-4 a filter with no matches offers one action that clears it',
    (tester) async {
      await pumpScreen(tester, const _Screen('Activity', _openActivity));
      await tester.enterText(
        find.byKey(const ValueKey('activity_search_field')),
        'no such payee',
      );
      await tester.pumpAndSettle();
      expect(find.text('No transactions match your filter.'), findsOneWidget);

      await _tapKey(tester, 'activity_clear_filters');
      expect(find.text('No transactions match your filter.'), findsNothing);
      expect(find.byKey(const ValueKey('txn_row_food-1')), findsOneWidget);
    },
  );

  test('ERR-1 amount fields accept digits and one "." with at most 2 decimals',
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
  });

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
      await _seed(db, onboarded: true);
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
      final tile = find.byKey(const ValueKey('settings_export_csv_tile'));
      await tester.scrollUntilVisible(tile, 200);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      for (var i = 0;
          i < 60 && find.byType(SnackBar).evaluate().isEmpty;
          i++) {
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

void _checkSpans(InlineSpan span, TextStyle? inherited, List<String> out) {
  final style = inherited?.merge(span.style) ?? span.style;
  if (span is TextSpan) {
    final text = span.text ?? '';
    final size = style?.fontSize;
    if (text.trim().isNotEmpty && size != null && size < 12) {
      out.add('"$text" ${size}sp < 12sp');
    }
    final hasTabular = style?.fontFeatures?.any(
          (f) => f.feature == 'tnum',
        ) ??
        false;
    if (RegExp(r'GH₵\s?[\d•]').hasMatch(text) && !hasTabular) {
      out.add('"$text" money without tabular figures');
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      _checkSpans(child, style, out);
    }
  }
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
