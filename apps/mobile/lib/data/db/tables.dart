import 'package:drift/drift.dart';
import 'package:wally_parser/wally_parser.dart';

/// Parse lifecycle status for a stored raw SMS message.
enum ParseStatus {
  parsed,
  unrecognised,
  notTransaction,
  dismissed,
}

/// Origin channel of a stored transaction.
enum TxnSource {
  smsLive,
  smsBackfill,
  quickLog,
  manual,
}

/// Accounting kind for a ledger category.
enum CategoryKind {
  spend,
  income,
  transfer,
  cash,
  fee,
}

/// Transaction attribute matched by a [CategoryRules] entry.
enum MatchField {
  counterpartyId,
  counterpartyName,
}

/// Persisted Android SMS permission state machine.
enum SmsPermissionState {
  notAsked,
  granted,
  denied,
  restricted,
  revoked,
}

/// Raw SMS messages captured from allowlisted senders.
class RawMessages extends Table {
  TextColumn get id => text()();
  IntColumn get smsId => integer().nullable()();
  TextColumn get sender => text()();
  TextColumn get body => text()();
  TextColumn get bodyHash => text()();
  IntColumn get receivedAt => integer()();
  TextColumn get parseStatus => textEnum<ParseStatus>()();
  IntColumn get parserVersion => integer()();
  TextColumn get transactionId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
        {sender, bodyHash},
      ];
}

/// Parsed, quick-logged, and manually entered ledger transactions.
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get provider => text()();
  TextColumn get providerTxnId => text().nullable()();
  TextColumn get dedupKey => text().unique()();
  TextColumn get type => textEnum<TransactionType>().nullable()();
  TextColumn get direction => textEnum<Direction>()();
  IntColumn get amountPesewas => integer()();
  IntColumn get feePesewas => integer().withDefault(const Constant(0))();
  IntColumn get taxPesewas => integer().withDefault(const Constant(0))();
  IntColumn get balanceAfterPesewas => integer().nullable()();
  TextColumn get counterpartyName => text().nullable()();
  TextColumn get counterpartyId => text().nullable()();
  TextColumn get reference => text().nullable()();
  IntColumn get occurredAt => integer()();
  TextColumn get categoryId => text()();
  TextColumn get note => text().nullable()();
  TextColumn get source => textEnum<TxnSource>()();
  BoolColumn get drawFromCashPool =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get userEdited => boolean().withDefault(const Constant(false))();
  IntColumn get editedAt => integer().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// User-editable spend and special ledger categories.
@DataClassName('Category')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get slug => text()();
  TextColumn get icon => text()();
  TextColumn get colorHex => text()();
  TextColumn get kind => textEnum<CategoryKind>()();
  BoolColumn get excludeFromTotals =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Auto-categorisation rules keyed by normalised counterparty ID or name.
class CategoryRules extends Table {
  TextColumn get id => text()();
  TextColumn get matchField => textEnum<MatchField>()();
  TextColumn get matchValue => text()();
  TextColumn get categoryId => text()();
  IntColumn get createdAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Single-row (`id = 1`) monthly budget configuration.
class BudgetPlan extends Table {
  IntColumn get id => integer()();
  IntColumn get cycleStartDay => integer().withDefault(const Constant(1))();
  IntColumn get budgetPesewas => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Single-row (`id = 1`) local app state and user preferences.
class AppState extends Table {
  IntColumn get id => integer()();
  BoolColumn get onboardingDone =>
      boolean().withDefault(const Constant(false))();
  TextColumn get smsPermissionState => textEnum<SmsPermissionState>()
      .withDefault(const Constant('notAsked'))();
  IntColumn get lastInboxScanAt => integer().nullable()();
  TextColumn get themeMode =>
      text().withDefault(const Constant('system'))();
  /// Hides every amount in the app (Settings).
  BoolColumn get balanceBlur =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get appLockEnabled =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get notificationPermissionAsked =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get notificationSortUsed =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get showWally => boolean().withDefault(const Constant(true))();

  /// Hides only the figure at the top of Today (its eye button).
  BoolColumn get hideTopAmount =>
      boolean().withDefault(const Constant(false))();

  /// Comma-separated `WallyGuide` names the user has dismissed.
  TextColumn get guidesSeen => text().withDefault(const Constant(''))();

  BoolColumn get dailyReminderEnabled =>
      boolean().withDefault(const Constant(false))();

  /// Minutes after midnight in Accra. 1200 is 20:00.
  IntColumn get dailyReminderMinute =>
      integer().withDefault(const Constant(1200))();

  @override
  Set<Column> get primaryKey => {id};
}
