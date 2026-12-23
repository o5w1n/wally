import 'models.dart';
import 'mtn_momo_parser.dart';

/// Pre-parse guard that filters out OTP/PIN notices, failed transactions, and
/// promotional SMS before template matching runs.
abstract final class OtpPromoGuard {
  /// An amount and a transaction id together: a receipt, readable or not.
  static final RegExp _amountPattern = RegExp(
    r'\bGHS\s*\d[\d,]*\.\d{2}\b',
    caseSensitive: false,
  );
  static final RegExp _transactionIdPattern = RegExp(
    r'\btransaction\s+id:\s*\d+',
    caseSensitive: false,
  );

  /// Words that MTN also puts in the footer of a real receipt. A receipt with
  /// one of these is kept, so it can reach Unrecognised.
  static final List<RegExp> _footerWords = <RegExp>[
    RegExp(r'\bpin\b', caseSensitive: false),
    RegExp(r'\bbonus\b', caseSensitive: false),
    RegExp(r'\bpromo\b', caseSensitive: false),
  ];

  static final List<({RegExp pattern, String reason})>
  _rules = <({RegExp pattern, String reason})>[
    (pattern: RegExp(r'\botp\b', caseSensitive: false), reason: 'otp_or_pin'),
    (
      pattern: RegExp(r'\bone[- ]time\s+password\b', caseSensitive: false),
      reason: 'otp_or_pin',
    ),
    (
      pattern: RegExp(r'\bverification\s+code\b', caseSensitive: false),
      reason: 'otp_or_pin',
    ),
    (pattern: _footerWords[0], reason: 'otp_or_pin'),
    (
      pattern: RegExp(r'\bfailed\b', caseSensitive: false),
      reason: 'failed_transaction',
    ),
    (
      pattern: RegExp(r'\bdeclined\b', caseSensitive: false),
      reason: 'failed_transaction',
    ),
    (
      pattern: RegExp(r'\bunsuccessful\b', caseSensitive: false),
      reason: 'failed_transaction',
    ),
    (
      pattern: RegExp(r'\binsufficient\s+balance\b', caseSensitive: false),
      reason: 'failed_transaction',
    ),
    (pattern: _footerWords[1], reason: 'promo'),
    (pattern: _footerWords[2], reason: 'promo'),
  ];

  /// Returns a rejection reason string (e.g. `'otp_or_pin'`,
  /// `'failed_transaction'`, or `'promo'`) if [body] is not a completed
  /// transaction SMS, or `null` if parsing should proceed.
  static String? check(String body) {
    final isReceipt =
        _amountPattern.hasMatch(body) && _transactionIdPattern.hasMatch(body);
    for (final rule in _rules) {
      if (isReceipt && _footerWords.contains(rule.pattern)) continue;
      if (rule.pattern.hasMatch(body)) {
        if (const MtnMomoParser().parse('MobileMoney', body, 0) is Parsed) {
          return null;
        }
        return rule.reason;
      }
    }
    return null;
  }
}
