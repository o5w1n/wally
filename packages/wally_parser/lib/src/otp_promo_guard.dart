import 'models.dart';
import 'mtn_momo_parser.dart';

/// Pre-parse guard that filters out OTP/PIN notices, failed transactions, and
/// promotional SMS before template matching runs.
abstract final class OtpPromoGuard {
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
    (pattern: RegExp(r'\bpin\b', caseSensitive: false), reason: 'otp_or_pin'),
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
    (pattern: RegExp(r'\bbonus\b', caseSensitive: false), reason: 'promo'),
    (pattern: RegExp(r'\bpromo\b', caseSensitive: false), reason: 'promo'),
  ];

  /// Returns a rejection reason string (e.g. `'otp_or_pin'`,
  /// `'failed_transaction'`, or `'promo'`) if [body] is not a completed
  /// transaction SMS, or `null` if parsing should proceed.
  static String? check(String body) {
    for (final rule in _rules) {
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
