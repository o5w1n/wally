import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Computes canonical SHA-256 hashes of SMS bodies for deduplication.
abstract final class BodyHash {
  static final RegExp _whitespaceRuns = RegExp(r'\s+');

  /// Normalises whitespace runs in [body] to single spaces, trims outer
  /// whitespace, and returns the lowercase UTF-8 SHA-256 hex digest.
  static String of(String body) {
    final normalized = body.trim().replaceAll(_whitespaceRuns, ' ');
    return sha256.convert(utf8.encode(normalized)).toString();
  }
}
