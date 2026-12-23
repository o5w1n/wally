/// Pure-Dart parsing, redaction, and offline quick-log engine for Wally.
library;

export 'src/alert_hints.dart';
export 'src/alert_redactor.dart';
export 'src/models.dart';
export 'src/momo_vocabulary.dart';
export 'src/money.dart';
export 'src/mtn_momo_parser.dart';
export 'src/otp_promo_guard.dart';
export 'src/parser_registry.dart';
export 'src/quick_log_parser.dart';

/// Readiness sentinel confirming the pure-Dart parser package resolves cleanly.
const bool wallyParserReady = true;
