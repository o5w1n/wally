import 'package:flutter/foundation.dart';

/// Safe diagnostic logger that strips all output in release builds.
///
/// Never pass SMS bodies, amounts, counterparty names, or phone numbers.
abstract final class WallyLogger {
  static void info(String tag, String message) {
    if (!kReleaseMode) {
      debugPrint('[Wally/$tag] $message');
    }
  }

  static void warn(String tag, String message) {
    if (!kReleaseMode) {
      debugPrint('[Wally/$tag] WARN: $message');
    }
  }
}
