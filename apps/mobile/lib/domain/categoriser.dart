import 'package:wally_parser/wally_parser.dart';

import '../data/db/tables.dart';
import '../data/db/wally_database.dart';

/// Resolves a transaction's initial category ID using FR-10 precedence.
abstract final class Categoriser {
  static final RegExp _whitespaceRuns = RegExp(r'\s+');

  /// Resolves category precedence:
  /// 1. [MatchField.counterpartyId] rule (exact lowercase trimmed match)
  /// 2. [MatchField.counterpartyName] rule (normalised lowercase trimmed match)
  /// 3. Transaction [type] default slug
  /// 4. Fallback to `not_sorted_yet`
  static String categorise({
    TransactionType? type,
    String? counterpartyId,
    String? counterpartyName,
    required List<CategoryRule> rules,
    required Map<String, String> slugToCategoryId,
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

    final slug = _defaultSlugForType(type);
    final resolved =
        slugToCategoryId[slug] ?? slugToCategoryId['not_sorted_yet'];
    if (resolved == null) {
      throw StateError('Missing category mapping for slug "$slug".');
    }
    return resolved;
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
