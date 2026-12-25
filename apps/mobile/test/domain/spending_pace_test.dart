import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/data/db/default_categories.dart';
import 'package:wally_mobile/data/db/tables.dart';
import 'package:wally_mobile/data/db/wally_database.dart';
import 'package:wally_mobile/domain/spending_pace.dart';
import 'package:wally_parser/wally_parser.dart';

void main() {
  late WallyDatabase db;
  var nextId = 0;

  setUp(() async {
    db = WallyDatabase.inMemory();
    await db.seedDefaults();
  });

  tearDown(() => db.close());

  Future<void> pay(
    DateTime at,
    int pesewas, {
    int fee = 0,
    String category = DefaultCategoryIds.foodMarket,
    TxnSource source = TxnSource.smsBackfill,
  }) {
    final id = 'pace-${nextId++}';
    return db.transactionDao.insertTransaction(
      TransactionsCompanion.insert(
        id: id,
        provider: 'MTN_MOMO',
        dedupKey: 'MTN_MOMO|$id',
        direction: Direction.outflow,
        amountPesewas: pesewas,
        feePesewas: Value(fee),
        occurredAt: at.millisecondsSinceEpoch,
        categoryId: category,
        source: source,
        createdAt: at.millisecondsSinceEpoch,
        updatedAt: at.millisecondsSinceEpoch,
      ),
    );
  }

  Future<SpendingPace> paceAt(DateTime now, {int startDay = 1}) async =>
      SpendingPace.compute(
        rows: await db.transactionDao
            .watchActiveTransactionsNewestFirst()
            .first,
        nowUtc: now,
        cycleStartDay: startDay,
      );

  test(
    'adds each day up to yesterday, fees included and transfers left out',
    () async {
      await pay(DateTime.utc(2026, 12, 1, 9), 1000, fee: 50);
      await pay(DateTime.utc(2026, 12, 3, 9), 2000);
      await pay(
        DateTime.utc(2026, 12, 3, 10),
        9000,
        category: DefaultCategoryIds.transfers,
      );
      await pay(DateTime.utc(2026, 12, 4, 7), 7000);
      final pace = await paceAt(DateTime.utc(2026, 12, 4, 8));
      expect(pace.soFar, [1050, 1050, 3050]);
      expect(pace.soFarPesewas, 3050);
    },
  );

  test('has nothing to compare on the first day of a cycle', () async {
    await pay(DateTime.utc(2026, 11, 1), 5000);
    await pay(DateTime.utc(2026, 12, 1, 9), 2000);
    final pace = await paceAt(DateTime.utc(2026, 12, 1, 23, 59));
    expect(pace.hasUsual, isTrue);
    expect(pace.hasStarted, isFalse);
    expect(pace.soFar, isEmpty);
    expect(pace.verdict, PaceVerdict.usual);

    final next = await paceAt(DateTime.utc(2026, 12, 2));
    expect(next.soFar, [2000]);
    expect(next.usualPesewas, 5000);
  });

  test('has no usual until a whole past cycle is covered', () async {
    expect((await paceAt(DateTime.utc(2026, 12, 4))).soFar, [0, 0, 0]);

    await pay(DateTime.utc(2026, 11, 2), 5000);
    var pace = await paceAt(DateTime.utc(2026, 12, 4));
    expect(pace.hasUsual, isFalse);
    expect(pace.usual, isEmpty);

    await pay(DateTime.utc(2026, 11, 1, 23, 59), 1000);
    pace = await paceAt(DateTime.utc(2026, 12, 4));
    expect(pace.pastCycles, 1);
    expect(pace.usualPesewas, 6000);
  });

  test('averages the cycles it has, at most three, rounding down', () async {
    await pay(DateTime.utc(2026, 10, 1), 1000);
    await pay(DateTime.utc(2026, 11, 2), 2001);
    var pace = await paceAt(DateTime.utc(2026, 12, 2));
    expect(pace.pastCycles, 2);
    expect(pace.usual.take(2), [500, 1500]);

    await pay(DateTime.utc(2026, 9, 1), 3000);
    await pay(DateTime.utc(2026, 8, 1), 900000);
    pace = await paceAt(DateTime.utc(2026, 12, 3));
    expect(pace.pastCycles, 3);
    expect(pace.usualPesewas, (3000 + 1000 + 2001) ~/ 3);
  });

  test(
    "a shorter cycle's final total stands in for its missing days",
    () async {
      // February 2026 has 28 days, March has 31.
      await pay(DateTime.utc(2026, 2, 1), 1000);
      await pay(DateTime.utc(2026, 2, 28), 4000);
      final pace = await paceAt(DateTime.utc(2026, 3, 30));
      expect(pace.usual, hasLength(31));
      expect(pace.usual[26], 1000);
      expect(pace.usual.sublist(27), everyElement(5000));
    },
  );

  test('a longer past cycle is cut to the days this one has', () async {
    await pay(DateTime.utc(2026, 1, 1), 1000);
    await pay(DateTime.utc(2026, 1, 31), 9000);
    final pace = await paceAt(DateTime.utc(2026, 2, 28));
    expect(pace.usual, hasLength(28));
    expect(pace.usual.last, 1000);
  });

  test('follows the payday cycle', () async {
    await pay(DateTime.utc(2026, 11, 15), 700);
    await pay(DateTime.utc(2026, 12, 14, 23), 300);
    await pay(DateTime.utc(2026, 12, 15), 400);
    final pace = await paceAt(DateTime.utc(2026, 12, 16), startDay: 15);
    expect(pace.soFar, [400]);
    expect(pace.usualPesewas, 700);
    expect(pace.usual.last, 1000);
  });

  test("one old payment typed in by hand doesn't cover the past", () async {
    await pay(DateTime.utc(2026, 9, 1), 5000, source: TxnSource.manual);
    await pay(DateTime.utc(2026, 11, 20), 2000);
    expect((await paceAt(DateTime.utc(2026, 12, 4))).hasUsual, isFalse);
  });

  test('someone who only logs by hand still gets a usual', () async {
    await pay(DateTime.utc(2026, 11, 1), 5000, source: TxnSource.quickLog);
    expect((await paceAt(DateTime.utc(2026, 12, 4))).pastCycles, 1);
  });

  test('names a difference only past a twentieth of the usual and a cedi', () {
    PaceVerdict verdict(int soFar, int usual) =>
        SpendingPace(soFar: [soFar], usual: [usual], pastCycles: 1).verdict;
    expect(verdict(10500, 10000), PaceVerdict.usual);
    expect(verdict(10501, 10000), PaceVerdict.more);
    expect(verdict(9500, 10000), PaceVerdict.usual);
    expect(verdict(9499, 10000), PaceVerdict.less);
    expect(verdict(99, 0), PaceVerdict.usual);
    expect(verdict(100, 0), PaceVerdict.more);
  });
}
