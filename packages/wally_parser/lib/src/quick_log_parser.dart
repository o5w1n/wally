import 'models.dart';
import 'money.dart';

/// Structured draft produced by [QuickLogParser.parse].
///
/// [amountPesewas] is exact integer pesewas (`1 GHS = 100 pesewas`).
/// [confidence] is a classifier score in `0.0..1.0` (never monetary).
class QuickLogDraft {
  final int? amountPesewas;
  final Direction direction;
  final String? categorySlug;
  final String note;
  final bool drawFromCashPool;
  final double confidence;

  const QuickLogDraft({
    this.amountPesewas,
    required this.direction,
    this.categorySlug,
    required this.note,
    required this.drawFromCashPool,
    required this.confidence,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is QuickLogDraft &&
        other.amountPesewas == amountPesewas &&
        other.direction == direction &&
        other.categorySlug == categorySlug &&
        other.note == note &&
        other.drawFromCashPool == drawFromCashPool &&
        other.confidence == confidence;
  }

  @override
  int get hashCode => Object.hash(
    amountPesewas,
    direction,
    categorySlug,
    note,
    drawFromCashPool,
    confidence,
  );

  /// Privacy-safe string representation omitting monetary amounts and note text.
  @override
  String toString() =>
      'QuickLogDraft(direction: ${direction.name}, categorySlug: $categorySlug, drawFromCashPool: $drawFromCashPool, confidence: $confidence)';
}

/// Offline quick-log parser turning short free-text entries into [QuickLogDraft]s.
abstract final class QuickLogParser {
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _edgePunctuationPattern = RegExp(
    r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$',
    unicode: true,
  );
  static final RegExp _leadingAmountPunctuation = RegExp(r'^[(!?;:]+');
  static final RegExp _trailingAmountPunctuation = RegExp(r'[),.!?;:]+$');
  static final RegExp _standaloneCurrencyPattern = RegExp(
    r'^(?:GHS|GH₵|GHC)$',
    caseSensitive: false,
  );

  static const Map<String, String> _lexicon = {
    // food_market
    'food': 'food_market',
    'groceries': 'food_market',
    'waakye': 'food_market',
    'gob3': 'food_market',
    'jollof': 'food_market',
    'fufu': 'food_market',
    'banku': 'food_market',
    'kenkey': 'food_market',
    'market': 'food_market',
    // transport_fuel
    'transport': 'transport_fuel',
    'trotro': 'transport_fuel',
    'bolt': 'transport_fuel',
    'uber': 'transport_fuel',
    'yango': 'transport_fuel',
    'taxi': 'transport_fuel',
    'fuel': 'transport_fuel',
    // utilities_bills
    'electricity': 'utilities_bills',
    'ecg': 'utilities_bills',
    'gwcl': 'utilities_bills',
    'prepaid': 'utilities_bills',
    // airtime_data
    'airtime': 'airtime_data',
    'bundle': 'airtime_data',
    'data': 'airtime_data',
    // health_pharmacy
    'medicine': 'health_pharmacy',
    'hospital': 'health_pharmacy',
    'pharmacy': 'health_pharmacy',
    // family_gifts
    'gift': 'family_gifts',
    // rent_housing
    'rent': 'rent_housing',
    // income
    'received': 'income',
    'salary': 'income',
    'freelance': 'income',
  };

  static const Set<String> _inflowKeywords = {
    'received',
    'salary',
    'freelance',
  };

  /// Parses [input] offline into a [QuickLogDraft].
  ///
  /// When [hasCashPool] is true and [input] mentions the whole word `cash`
  /// (case-insensitive), [QuickLogDraft.drawFromCashPool] is `true`.
  /// [counterpartyRules] map case-insensitive counterparty words/phrases to
  /// category slugs and take precedence over the built-in lexicon.
  static QuickLogDraft parse(
    String input, {
    bool hasCashPool = false,
    Map<String, String> counterpartyRules = const {},
  }) {
    final normalized = input.trim().replaceAll(_whitespacePattern, ' ');
    if (normalized.isEmpty) {
      return const QuickLogDraft(
        amountPesewas: null,
        direction: Direction.outflow,
        categorySlug: null,
        note: '',
        drawFromCashPool: false,
        confidence: 0.0,
      );
    }

    final tokens = normalized.split(' ');
    final amounts = <_AmountToken>[];
    final wordTokens = <String>[];

    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      final candidate = _stripAmountOuterPunctuation(token);
      final pesewas = Money.tryParsePesewas(candidate);
      if (pesewas != null) {
        amounts.add(_AmountToken(startIndex: i, endIndex: i, pesewas: pesewas));
        continue;
      }

      if (i + 1 < tokens.length &&
          _standaloneCurrencyPattern.hasMatch(candidate)) {
        final nextCandidate = _stripAmountOuterPunctuation(tokens[i + 1]);
        final foldedPesewas = Money.tryParsePesewas('$candidate $nextCandidate');
        if (foldedPesewas != null) {
          amounts.add(
            _AmountToken(startIndex: i, endIndex: i + 1, pesewas: foldedPesewas),
          );
          i++;
          continue;
        }
      }

      final cleaned = token
          .replaceAll(_edgePunctuationPattern, '')
          .toLowerCase();
      if (cleaned.isNotEmpty) {
        wordTokens.add(cleaned);
      }
    }

    final drawFromCashPool = hasCashPool && wordTokens.contains('cash');

    final counterpartyCategory = _matchCounterpartyRule(
      normalized,
      counterpartyRules,
    );
    final hasInflowKeyword = wordTokens.any(_inflowKeywords.contains);
    final isInflow = counterpartyCategory == 'income' || hasInflowKeyword;
    final categorySlug =
        counterpartyCategory ??
        (isInflow ? 'income' : _matchLexicon(wordTokens));
    final direction = isInflow ? Direction.inflow : Direction.outflow;

    final String note;
    if (amounts.length == 1) {
      final singleAmount = amounts.single;
      final remaining = [
        for (var i = 0; i < tokens.length; i++)
          if (i < singleAmount.startIndex || i > singleAmount.endIndex) tokens[i],
      ].join(' ');
      note = remaining.isEmpty ? normalized : remaining;
    } else {
      note = normalized;
    }

    final int? amountPesewas;
    final double confidence;

    if (amounts.isEmpty) {
      amountPesewas = null;
      confidence = categorySlug != null ? 0.35 : 0.0;
    } else if (amounts.length >= 2) {
      amountPesewas = amounts.first.pesewas;
      confidence = 0.4;
    } else {
      amountPesewas = amounts.single.pesewas;
      if (counterpartyCategory != null) {
        confidence = 0.95;
      } else if (categorySlug != null) {
        confidence = 0.9;
      } else {
        confidence = 0.6;
      }
    }

    return QuickLogDraft(
      amountPesewas: amountPesewas,
      direction: direction,
      categorySlug: categorySlug,
      note: note,
      drawFromCashPool: drawFromCashPool,
      confidence: confidence,
    );
  }

  static String? _matchCounterpartyRule(
    String normalizedInput,
    Map<String, String> counterpartyRules,
  ) {
    if (counterpartyRules.isEmpty) {
      return null;
    }

    final normalizedLower = normalizedInput.toLowerCase();
    final entries = <MapEntry<String, String>>[];
    for (final entry in counterpartyRules.entries) {
      final normKey = entry.key
          .trim()
          .replaceAll(_whitespacePattern, ' ')
          .toLowerCase();
      if (normKey.isNotEmpty) {
        entries.add(MapEntry(normKey, entry.value));
      }
    }

    // Prefer longer phrase matches over shorter substring keys.
    entries.sort((a, b) => b.key.length.compareTo(a.key.length));

    for (final entry in entries) {
      final pattern = RegExp(
        '(?<![\\p{L}\\p{N}])${RegExp.escape(entry.key)}(?![\\p{L}\\p{N}])',
        unicode: true,
      );
      if (pattern.hasMatch(normalizedLower)) {
        return entry.value;
      }
    }

    return null;
  }

  static String _stripAmountOuterPunctuation(String token) {
    return token
        .replaceFirst(_leadingAmountPunctuation, '')
        .replaceFirst(_trailingAmountPunctuation, '');
  }

  static String? _matchLexicon(List<String> wordTokens) {
    for (final token in wordTokens) {
      final category = _lexicon[token];
      if (category != null) {
        return category;
      }
    }
    return null;
  }
}

class _AmountToken {
  final int startIndex;
  final int endIndex;
  final int pesewas;

  const _AmountToken({
    required this.startIndex,
    required this.endIndex,
    required this.pesewas,
  });
}
