import 'package:wally_parser/wally_parser.dart';

/// Builds deterministic deduplication keys for ledger transactions.
abstract final class DedupKey {
  /// Returns `<PROVIDER>|<providerTxnId>` when [txn.providerTxnId] is
  /// non-empty, or `<PROVIDER>|body:<bodyHash>` otherwise.
  static String forParsed({
    required String provider,
    required ParsedTransaction txn,
    required String bodyHash,
  }) {
    final normalizedProvider = _normalizeProvider(provider);
    final txnId = txn.providerTxnId?.trim();
    if (txnId != null && txnId.isNotEmpty) {
      return forProviderTxnId(provider: provider, providerTxnId: txnId);
    }
    return '$normalizedProvider|body:$bodyHash';
  }

  /// The key of the transaction the provider knows as [providerTxnId].
  static String forProviderTxnId({
    required String provider,
    required String providerTxnId,
  }) => '${_normalizeProvider(provider)}|$providerTxnId';

  /// Returns the deduplication key for a manually entered or quick-logged
  /// transaction identified by [uuidV7].
  static String forManual(String uuidV7) => 'manual|$uuidV7';

  static String _normalizeProvider(String provider) {
    final cleaned = provider.trim().toUpperCase();
    if (cleaned == 'MTNMOMO' || cleaned == 'MTN_MOMO') {
      return 'MTN_MOMO';
    }
    return cleaned;
  }
}
