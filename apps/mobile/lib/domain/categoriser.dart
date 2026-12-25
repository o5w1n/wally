import 'package:wally_parser/wally_parser.dart';

import '../data/db/default_categories.dart';
import '../data/db/tables.dart';
import '../data/db/wally_database.dart';

/// Resolves a transaction's initial category ID using FR-10 precedence.
abstract final class Categoriser {
  static final RegExp _whitespaceRuns = RegExp(r'\s+');
  static final RegExp _nonWords = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  /// Resolves category precedence:
  /// 1. [MatchField.counterpartyId] rule (exact lowercase trimmed match)
  /// 2. [MatchField.counterpartyName] rule (normalised lowercase trimmed match)
  /// 3. Transaction [type] default slug
  /// 4. Fallback to `not_sorted_yet`
  ///
  /// A clear [reference] on money sent beats a rule's category, see
  /// [ruleOrReference].
  static String categorise({
    TransactionType? type,
    String? counterpartyId,
    String? counterpartyName,
    String? reference,
    required List<CategoryRule> rules,
    required Map<String, String> slugToCategoryId,
  }) {
    final ruleCategoryId = ruleCategoryFor(
      counterpartyId: counterpartyId,
      counterpartyName: counterpartyName,
      rules: rules,
    );
    if (ruleCategoryId != null) {
      return type?.direction == Direction.outflow
          ? ruleOrReference(
              ruleCategoryId: ruleCategoryId,
              reference: reference,
              slugToCategoryId: slugToCategoryId,
            )
          : ruleCategoryId;
    }

    final slug = _defaultSlugForType(type);
    final resolved =
        slugToCategoryId[slug] ?? slugToCategoryId['not_sorted_yet'];
    if (resolved == null) {
      throw StateError('Missing category mapping for slug "$slug".');
    }
    return resolved;
  }

  /// Where a payment that matches a rule goes. One name can stand for many
  /// kinds of payment ("TELECEL PUSH"), so what the user typed in MoMo wins
  /// when it clearly names another spending category (spec §7.5).
  ///
  /// A rule into a special category such as Transfers is about who was paid,
  /// so it always holds.
  static String ruleOrReference({
    required String ruleCategoryId,
    required String? reference,
    required Map<String, String> slugToCategoryId,
  }) {
    if (DefaultCategoryIds.protected.contains(ruleCategoryId)) {
      return ruleCategoryId;
    }
    return slugToCategoryId[_clearSlug(reference)] ?? ruleCategoryId;
  }

  /// The one spending category the words in [reference] name. Null when they
  /// name none, or more than one.
  static String? _clearSlug(String? reference) {
    final slugs = {
      for (final word in (reference ?? '').split(_nonWords))
        ?QuickLogParser.parse(word).categorySlug,
    };
    return slugs.length == 1 && slugs.single != 'income' ? slugs.single : null;
  }

  /// The category of the "Always" rule for this counterparty, if there is one.
  static String? ruleCategoryFor({
    required String? counterpartyId,
    required String? counterpartyName,
    required List<CategoryRule> rules,
  }) {
    final normalizedId = counterpartyId?.trim().toLowerCase();
    if (normalizedId != null && normalizedId.isNotEmpty) {
      for (final rule in rules) {
        if (rule.deletedAt != null) continue;
        if (rule.matchField == MatchField.counterpartyId &&
            rule.matchValue.trim().toLowerCase() == normalizedId) {
          return rule.categoryId;
        }
      }
    }

    final normalizedName = counterpartyName == null
        ? null
        : _normalizeText(counterpartyName);
    if (normalizedName != null && normalizedName.isNotEmpty) {
      for (final rule in rules) {
        if (rule.deletedAt != null) continue;
        if (rule.matchField == MatchField.counterpartyName &&
            _normalizeText(rule.matchValue) == normalizedName) {
          return rule.categoryId;
        }
      }
    }

    return null;
  }

  static String? normalizeId(String? value) {
    final trimmed = value?.trim().toLowerCase();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static String? normalizeName(String? value) {
    if (value == null) return null;
    final normalized = _normalizeText(value);
    return normalized.isEmpty ? null : normalized;
  }

  static String _normalizeText(String value) =>
      value.trim().replaceAll(_whitespaceRuns, ' ').toLowerCase();

  static String _defaultSlugForType(TransactionType? type) {
    return switch (type) {
      TransactionType.airtimeData => 'airtime_data',
      TransactionType.billPayment => 'utilities_bills',
      TransactionType.cashOut || TransactionType.cashIn => 'cash',
      TransactionType.transferIn || TransactionType.interest => 'income',
      TransactionType.bankTransferIn ||
      TransactionType.bankTransferOut =>
        'transfers',
      TransactionType.transferOut || null => 'not_sorted_yet',
    };
  }
}
