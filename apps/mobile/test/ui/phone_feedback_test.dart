import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/providers/app_providers.dart';
import 'package:wally_mobile/providers/daily_loop_providers.dart';
import 'package:wally_mobile/ui/onboarding/welcome_screen.dart';
import 'package:wally_mobile/ui/shared/wally_card.dart';
import 'package:wally_mobile/ui/shared/wally_mascot.dart';
import 'package:wally_mobile/ui/shell/wally_dock.dart';
import 'package:wally_mobile/ui/theme/wally_theme.dart';
import 'package:wally_mobile/ui/today/today_screen.dart';
import 'package:wally_parser/wally_parser.dart';

import '../support/montserrat.dart';

void main() {
  setUpAll(loadMontserrat);

  Finder k(String key) => find.byKey(ValueKey(key));

  group('the eye on Today', () {
    late WallyDatabase db;
    final now = DateTime.utc(2026, 12, 22, 12);

    setUp(() async {
      db = WallyDatabase.inMemory();
      await db.seedDefaults();
      await db.transactionDao.insertTransaction(
        TransactionsCompanion.insert(
          id: 't1',
          provider: 'MTN_MOMO',
          dedupKey: 'MTN_MOMO|t1',
          type: const Value(TransactionType.transferOut),
          direction: Direction.outflow,
          amountPesewas: 3500,
          balanceAfterPesewas: const Value(59603),
          counterpartyName: const Value('KOFI STORES'),
          occurredAt: now.millisecondsSinceEpoch,
          categoryId: DefaultCategoryIds.foodMarket,
          source: TxnSource.smsBackfill,
          createdAt: now.millisecondsSinceEpoch,
          updatedAt: now.millisecondsSinceEpoch,
        ),
      );
    });
    tearDown(() => db.close());

    Future<void> pumpToday(WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 1400);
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
            clockProvider.overrideWithValue(() => now),
          ],
          child: MaterialApp(
            theme: WallyTheme.light(),
            home: const TodayScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder row(String text) => find.descendant(
      of: k('today_recent_card'),
      matching: find.textContaining(text, findRichText: true),
    );
    Finder hero(String text) => find.descendant(
      of: k('today_summary_hero_card'),
      matching: find.textContaining(text, findRichText: true),
    );

    testWidgets('covers the big number and leaves the rest of the page', (
      tester,
    ) async {
      await pumpToday(tester);
      expect(hero('596'), findsOneWidget);

      await tester.tap(k('today_balance_blur_button'));
      await tester.pumpAndSettle();
      expect(hero('596'), findsNothing);
      expect(hero('••••'), findsOneWidget);
      expect(row('35'), findsOneWidget);
      expect(
        tester.widget<WallyMascot>(find.byType(WallyMascot)).mood.name,
        'peeking',
      );

      await tester.tap(k('today_balance_blur_button'));
      await tester.pumpAndSettle();
      expect(hero('596'), findsOneWidget);
    });

    testWidgets('can show the big number while Settings hides every amount', (
      tester,
    ) async {
      await db.appStateDao.setBalanceBlur(true);
      await pumpToday(tester);
      expect(hero('596'), findsNothing);
      expect(row('35'), findsNothing);

      await tester.tap(k('today_balance_blur_button'));
      await tester.pumpAndSettle();
      expect(hero('596'), findsOneWidget);
      expect(row('35'), findsNothing);
    });
  });

  testWidgets('quick-log + is beside the dock on every tab', (tester) async {
    for (var tab = 0; tab < 3; tab++) {
      await tester.pumpWidget(
        MaterialApp(
          theme: WallyTheme.light(),
          home: Scaffold(
            bottomNavigationBar: WallyDock(
              currentIndex: tab,
              onSelect: (_) {},
              toSortCount: 0,
              onQuickLog: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(k('nav_quick_log'), findsOneWidget);
    }
  });

  testWidgets('light mode is plain white, with cards outlined on it', (
    tester,
  ) async {
    final theme = WallyTheme.light();
    final brand = theme.extension<WallyBrandPalette>()!;
    for (final color in [
      brand.page,
      brand.surface,
      theme.scaffoldBackgroundColor,
      theme.colorScheme.surface,
    ]) {
      expect(color, const Color(0xFFFFFFFF));
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const WallyCard(child: Text('card')),
      ),
    );
    final shape =
        tester
                .widget<Material>(
                  find.descendant(
                    of: find.byType(WallyCard),
                    matching: find.byType(Material),
                  ),
                )
                .shape
            as OutlinedBorder?;
    expect(shape?.side.style, BorderStyle.solid);
  });

  test('To sort shows a person, since it holds sends to people', () {
    final toSort = defaultCategorySeeds.firstWhere(
      (c) => c.id.value == DefaultCategoryIds.notSortedYet,
    );
    expect(categoryIconData(toSort.icon.value), Icons.person_outline);
  });

  group('onboarding slides', () {
    Future<void> pumpWelcome(WidgetTester tester, {bool still = false}) async {
      tester.view.physicalSize = const Size(412, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        routes: [GoRoute(path: '/', builder: (_, _) => const WelcomeScreen())],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          theme: WallyTheme.light(),
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!,
          ),
        ),
      );
    }

    Future<Set<Offset>> watch(WidgetTester tester, Finder card) async {
      final seen = <Offset>{};
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        seen.add(tester.getTopLeft(card));
      }
      return seen;
    }

    testWidgets('drift a few pixels, then come to rest', (tester) async {
      await pumpWelcome(tester);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(
        (await watch(tester, find.text('Airtime'))).length,
        greaterThan(5),
      );

      await tester.tap(k('welcome_next_button'));
      await tester.pumpAndSettle();
      final rest = tester.getTopLeft(find.text('MTN Airtime'));
      expect(tester.hasRunningAnimations, isFalse);

      await tester.tap(k('welcome_next_button'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final moved = await watch(tester, find.text('MTN Airtime'));
      expect(moved.length, greaterThan(5));
      for (final at in moved) {
        expect((at - rest).distance, lessThan(12));
      }
      await tester.pumpAndSettle();
    });

    testWidgets('stay still when animations are off', (tester) async {
      await pumpWelcome(tester, still: true);
      await tester.pumpAndSettle();
      expect((await watch(tester, find.text('Airtime'))).length, 1);
    });
  });
}
