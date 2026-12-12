/// Exact integer pesewas currency parsing and formatting for Ghana Cedis (GHS).
///
/// All values are represented as `int` pesewas (`1 GHS = 100 pesewas`).
/// `double` is never used.
abstract final class Money {
  static final RegExp _prefixPattern = RegExp(
    r'^(?:GHS|GH₵|GHC)\s*',
    caseSensitive: false,
  );
  static final RegExp _amountPattern = RegExp(r'^\d+(?:\.\d{1,2})?$');
  static final RegExp _groupedAmountPattern = RegExp(
    r'^\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?$',
  );

  // Signed 64-bit integer max divided by 100, to guard against overflow.
  static const int _maxWholeCedis = 92233720368547758;
  static const int _maxRemainderPesewas = 7;

  /// Parses [raw] into exact integer pesewas.
  ///
  /// Accepts optional `GHS`, `GH₵`, or `GHC` prefixes (case-insensitive),
  /// surrounding whitespace, and thousands commas. Rejects negative numbers,
  /// more than two decimal places, or malformed strings with [FormatException].
  static int parsePesewas(String raw) {
    final parsed = tryParsePesewas(raw);
    if (parsed == null) {
      throw const FormatException('Invalid GHS money amount');
    }
    return parsed;
  }

  /// Parses [raw] into exact integer pesewas, or returns `null` if invalid.
  static int? tryParsePesewas(String raw) {
    var normalized = raw.trim();
    normalized = normalized.replaceFirst(_prefixPattern, '');

    if (normalized.contains(',')) {
      if (!_groupedAmountPattern.hasMatch(normalized)) {
        return null;
      }
      normalized = normalized.replaceAll(',', '');
    } else if (!_amountPattern.hasMatch(normalized)) {
      return null;
    }

    final dotIndex = normalized.indexOf('.');
    final wholePart = dotIndex == -1
        ? normalized
        : normalized.substring(0, dotIndex);
    final fracPart = dotIndex == -1
        ? '00'
        : normalized.substring(dotIndex + 1).padRight(2, '0');

    final whole = int.tryParse(wholePart);
    final frac = int.tryParse(fracPart);
    if (whole == null || frac == null) {
      return null;
    }

    if (whole > _maxWholeCedis ||
        (whole == _maxWholeCedis && frac > _maxRemainderPesewas)) {
      return null;
    }

    return whole * 100 + frac;
  }

  /// Formats integer [pesewas] as a bare editable amount (`1250.50`): no
  /// symbol and no thousands separators, so it round-trips through
  /// [tryParsePesewas] and amount input fields.
  static String formatPlain(int pesewas) {
    final sign = pesewas < 0 ? '-' : '';
    final absPesewas = pesewas.abs();
    final frac = (absPesewas % 100).toString().padLeft(2, '0');
    return '$sign${absPesewas ~/ 100}.$frac';
  }

  /// Formats integer [pesewas] as a Ghana Cedi string (e.g. `GH₵1,250.50`).
  ///
  /// Negative amounts always include a leading `-` even when [showSign] is
  /// `false`. When [showSign] is `true`, strictly positive amounts include `+`.
  /// When [trimZeroDecimals] is `true`, `.00` is omitted for whole cedi values.
  static String formatGhs(
    int pesewas, {
    bool showSign = false,
    bool trimZeroDecimals = false,
  }) {
    final sign = pesewas < 0 ? '-' : (pesewas > 0 && showSign ? '+' : '');
    final absPesewas = pesewas.abs();
    final whole = absPesewas ~/ 100;
    final frac = absPesewas % 100;

    final wholeFormatted = _formatWithCommas(whole);
    final decimalPart = (trimZeroDecimals && frac == 0)
        ? ''
        : '.${frac.toString().padLeft(2, '0')}';

    return '${sign}GH₵$wholeFormatted$decimalPart';
  }

  static String _formatWithCommas(int value) {
    final digits = value.toString();
    if (digits.length <= 3) {
      return digits;
    }

    final buffer = StringBuffer();
    final firstGroupLength = digits.length % 3;
    var index = 0;

    if (firstGroupLength > 0) {
      buffer.write(digits.substring(0, firstGroupLength));
      index = firstGroupLength;
    }

    while (index < digits.length) {
      if (buffer.isNotEmpty) {
        buffer.write(',');
      }
      buffer.write(digits.substring(index, index + 3));
      index += 3;
    }

    return buffer.toString();
  }
}
