import 'momo_vocabulary.dart';

/// Half-open character range `[start, end)` within a redacted alert string.
class RedactedRange {
  /// Inclusive starting code-unit offset.
  final int start;

  /// Exclusive ending code-unit offset.
  final int end;

  /// Creates an immutable half-open character range.
  const RedactedRange(this.start, this.end);

  /// Extracts the substring `[start, end)` from [text].
  String slice(String text) => text.substring(start, end);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RedactedRange && other.start == start && other.end == end;
  }

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'RedactedRange($start, $end)';
}

/// Output of [AlertRedactor.redactWithRanges] containing masked text and the
/// exact ranges that were replaced.
class RedactedAlert {
  /// Redacted message text preserving original length and template tokens.
  final String text;

  /// Unmodifiable list of half-open ranges in [text] that were masked.
  final List<RedactedRange> hiddenRanges;

  /// Creates an immutable redacted alert payload.
  const RedactedAlert(this.text, this.hiddenRanges);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! RedactedAlert || other.text != text) return false;
    if (other.hiddenRanges.length != hiddenRanges.length) return false;
    for (var i = 0; i < hiddenRanges.length; i++) {
      if (other.hiddenRanges[i] != hiddenRanges[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(text, Object.hashAll(hiddenRanges));

  /// Privacy-safe string representation omitting message text.
  @override
  String toString() =>
      'RedactedAlert(length: ${text.length}, hiddenRanges: ${hiddenRanges.length})';
}

/// Masks names, free-text references, and long numeric identifiers from alert
/// bodies while preserving template vocabulary, amounts, dates, and offsets.
class AlertRedactor {
  static final RegExp _tokenPattern = RegExp(
    r'((?<![\d.,])(?:\d[\d,]*\.\d+|\d{1,3}(?:,\d{3})+)(?!\d))|(\p{L}+)|(\d+)',
    unicode: true,
  );

  final Set<String> _vocabulary;

  /// Creates an [AlertRedactor] combining [kMomoVocabulary] with optional
  /// lowercased [extraVocabulary] words.
  AlertRedactor({Set<String>? extraVocabulary})
    : _vocabulary = Set<String>.unmodifiable(<String>{
        ...kMomoVocabulary,
        if (extraVocabulary != null)
          ...extraVocabulary.map((word) => word.toLowerCase()),
      });

  /// Unmodifiable set of lowercased vocabulary words preserved unmasked.
  Set<String> get vocabulary => _vocabulary;

  /// Returns [body] with non-vocabulary words and 6+ digit numbers masked.
  String redact(String body) => redactWithRanges(body).text;

  /// Returns [body] redacted alongside the exact masked [RedactedRange] spans.
  RedactedAlert redactWithRanges(String body) {
    final buffer = StringBuffer();
    final hiddenRanges = <RedactedRange>[];
    var cursor = 0;

    for (final match in _tokenPattern.allMatches(body)) {
      if (match.start > cursor) {
        buffer.write(body.substring(cursor, match.start));
      }

      late final String replacement;
      late final bool isHidden;

      final amountGroup = match.group(1);
      final wordGroup = match.group(2);
      final digitsGroup = match.group(3);

      if (amountGroup != null) {
        replacement = amountGroup;
        isHidden = false;
      } else if (wordGroup != null) {
        if (_vocabulary.contains(wordGroup.toLowerCase())) {
          replacement = wordGroup;
          isHidden = false;
        } else {
          replacement = 'x' * wordGroup.length;
          isHidden = true;
        }
      } else if (digitsGroup != null) {
        if (digitsGroup.length < 6) {
          replacement = digitsGroup;
          isHidden = false;
        } else {
          replacement = _maskLongDigits(digitsGroup);
          isHidden = true;
        }
      } else {
        replacement = match.group(0)!;
        isHidden = false;
      }

      final start = buffer.length;
      buffer.write(replacement);
      if (isHidden) {
        hiddenRanges.add(RedactedRange(start, buffer.length));
      }

      cursor = match.end;
    }

    if (cursor < body.length) {
      buffer.write(body.substring(cursor));
    }

    return RedactedAlert(
      buffer.toString(),
      List<RedactedRange>.unmodifiable(hiddenRanges),
    );
  }

  static String _maskLongDigits(String digits) {
    final prefix = digits.startsWith('233')
        ? '233'
        : (digits.startsWith('0') ? '0' : '');
    final remaining = digits.substring(prefix.length);
    final fill = remaining.isNotEmpty && _isAllZeros(remaining) ? '1' : '0';
    return '$prefix${fill * remaining.length}';
  }

  static bool _isAllZeros(String value) {
    for (var i = 0; i < value.length; i++) {
      if (value.codeUnitAt(i) != 0x30) {
        return false;
      }
    }
    return true;
  }
}
