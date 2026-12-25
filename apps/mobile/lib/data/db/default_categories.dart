import 'package:drift/drift.dart';

import 'tables.dart';
import 'wally_database.dart';

/// Stable deterministic IDs for the 17 seeded default categories.
abstract final class DefaultCategoryIds {
  // 12 spending categories
  static const String foodMarket = 'cat_food_market';
  static const String transportFuel = 'cat_transport_fuel';
  static const String utilitiesBills = 'cat_utilities_bills';
  static const String airtimeData = 'cat_airtime_data';
  static const String rentHousing = 'cat_rent_housing';
  static const String healthPharmacy = 'cat_health_pharmacy';
  static const String diningOut = 'cat_dining_out';
  static const String shopping = 'cat_shopping';
  static const String entertainment = 'cat_entertainment';
  static const String familyGifts = 'cat_family_gifts';
  static const String savingsInvestments = 'cat_savings_investments';
  static const String loanRepayments = 'cat_loan_repayments';

  // 5 special categories
  static const String cash = 'cat_cash';
  static const String transfers = 'cat_transfers';
  static const String fees = 'cat_fees';
  static const String income = 'cat_income';
  static const String notSortedYet = 'cat_not_sorted_yet';

  /// The special categories Wally's sums depend on, so they can't be deleted.
  static const Set<String> protected = {
    cash,
    transfers,
    fees,
    income,
    notSortedYet,
  };
}

/// Default category seed definitions matching V1 spec §7.1.
const List<CategoriesCompanion> defaultCategorySeeds = <CategoriesCompanion>[
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.foodMarket),
    name: Value('Food & Market'),
    slug: Value('food_market'),
    icon: Value('shopping_basket'),
    colorHex: Value('#006640'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(1),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.transportFuel),
    name: Value('Transport & Fuel'),
    slug: Value('transport_fuel'),
    icon: Value('directions_car'),
    colorHex: Value('#AA6F00'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(2),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.utilitiesBills),
    name: Value('Utilities & Bills'),
    slug: Value('utilities_bills'),
    icon: Value('bolt'),
    colorHex: Value('#009BCF'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(3),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.airtimeData),
    name: Value('Airtime & Data'),
    slug: Value('airtime_data'),
    icon: Value('cell_tower'),
    colorHex: Value('#703388'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(4),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.rentHousing),
    name: Value('Rent & Housing'),
    slug: Value('rent_housing'),
    icon: Value('home'),
    colorHex: Value('#7668AA'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(5),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.healthPharmacy),
    name: Value('Health & Pharmacy'),
    slug: Value('health_pharmacy'),
    icon: Value('local_pharmacy'),
    colorHex: Value('#009159'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(6),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.diningOut),
    name: Value('Dining Out'),
    slug: Value('dining_out'),
    icon: Value('restaurant'),
    colorHex: Value('#8385FF'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(7),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.shopping),
    name: Value('Shopping'),
    slug: Value('shopping'),
    icon: Value('shopping_bag'),
    colorHex: Value('#B63985'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(8),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.entertainment),
    name: Value('Entertainment'),
    slug: Value('entertainment'),
    icon: Value('movie'),
    colorHex: Value('#DD66BC'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(9),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.familyGifts),
    name: Value('Family & Gifts'),
    slug: Value('family_gifts'),
    icon: Value('card_giftcard'),
    colorHex: Value('#7E4A00'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(10),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.savingsInvestments),
    name: Value('Savings & Investments'),
    slug: Value('savings_investments'),
    icon: Value('savings'),
    colorHex: Value('#8C9C00'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(11),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.loanRepayments),
    name: Value('Loan Repayments'),
    slug: Value('loan_repayments'),
    icon: Value('account_balance'),
    colorHex: Value('#1053B2'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(12),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.cash),
    name: Value('Cash'),
    slug: Value('cash'),
    icon: Value('payments'),
    colorHex: Value('#00A098'),
    kind: Value(CategoryKind.cash),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(13),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.transfers),
    name: Value('Transfers'),
    slug: Value('transfers'),
    icon: Value('swap_horiz'),
    colorHex: Value('#6B7280'),
    kind: Value(CategoryKind.transfer),
    excludeFromTotals: Value(true),
    isDefault: Value(true),
    sortOrder: Value(14),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.fees),
    name: Value('Fees'),
    slug: Value('fees'),
    icon: Value('receipt_long'),
    colorHex: Value('#D97706'),
    kind: Value(CategoryKind.fee),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(15),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.income),
    name: Value('Income'),
    slug: Value('income'),
    icon: Value('arrow_downward'),
    colorHex: Value('#16A34A'),
    kind: Value(CategoryKind.income),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(16),
  ),
  CategoriesCompanion(
    id: Value(DefaultCategoryIds.notSortedYet),
    name: Value('To sort'),
    slug: Value('not_sorted_yet'),
    icon: Value('person'),
    colorHex: Value('#F28C38'),
    kind: Value(CategoryKind.spend),
    excludeFromTotals: Value(false),
    isDefault: Value(true),
    sortOrder: Value(17),
  ),
];

/// Short names for the default categories, for alert buttons. Android gives
/// three buttons one row and cuts a longer label short ("Transport &…").
const _alertButtonLabels = {
  'Food & Market': 'Food',
  'Transport & Fuel': 'Transport',
  'Utilities & Bills': 'Bills',
  'Airtime & Data': 'Airtime',
  'Rent & Housing': 'Rent',
  'Health & Pharmacy': 'Health',
  'Entertainment': 'Fun',
  'Family & Gifts': 'Family',
  'Savings & Investments': 'Savings',
  'Loan Repayments': 'Loans',
};

/// The label for a category's alert button. A name the user chose is shown as
/// typed, and a short name one of [otherNames] already uses is not taken.
String alertButtonLabel(
  String name, {
  Iterable<String> otherNames = const [],
}) {
  final short = _alertButtonLabels[name];
  if (short == null) return name;
  final taken = otherNames.any(
    (other) => other.trim().toLowerCase() == short.toLowerCase(),
  );
  return taken ? name : short;
}
