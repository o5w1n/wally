/// Supported mobile money or financial SMS providers.
enum Provider { mtnMomo }

/// Cash-flow direction for a parsed transaction.
enum Direction { inflow, outflow }

/// Normalized transaction categories mapped to their cash-flow [direction].
enum TransactionType {
  transferIn(Direction.inflow),
  bankTransferIn(Direction.inflow),
  interest(Direction.inflow),
  cashIn(Direction.inflow),
  transferOut(Direction.outflow),
  bankTransferOut(Direction.outflow),
  airtimeData(Direction.outflow),
  billPayment(Direction.outflow),
  cashOut(Direction.outflow);

  /// Whether money entered or left the user's wallet.
  final Direction direction;

  const TransactionType(this.direction);
}

/// Immutable representation of a parsed financial transaction.
///
/// Monetary amounts are stored as exact integer pesewas (`1 GHS = 100 pesewas`).
/// [occurredAt] is UTC epoch milliseconds.
class ParsedTransaction {
  final TransactionType type;
  final int amountPesewas;
  final int? feePesewas;
  final int? taxPesewas;
  final int? balanceAfterPesewas;
  final String? counterpartyName;
  final String? counterpartyId;
  final String? reference;
  final String? providerTxnId;
  final int occurredAt;

  const ParsedTransaction({
    required this.type,
    required this.amountPesewas,
    this.feePesewas,
    this.taxPesewas,
    this.balanceAfterPesewas,
    this.counterpartyName,
    this.counterpartyId,
    this.reference,
    this.providerTxnId,
    required this.occurredAt,
  });

  /// Cash-flow direction derived from [type].
  Direction get direction => type.direction;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ParsedTransaction &&
        other.type == type &&
        other.amountPesewas == amountPesewas &&
        other.feePesewas == feePesewas &&
        other.taxPesewas == taxPesewas &&
        other.balanceAfterPesewas == balanceAfterPesewas &&
        other.counterpartyName == counterpartyName &&
        other.counterpartyId == counterpartyId &&
        other.reference == reference &&
        other.providerTxnId == providerTxnId &&
        other.occurredAt == occurredAt;
  }

  @override
  int get hashCode => Object.hash(
    type,
    amountPesewas,
    feePesewas,
    taxPesewas,
    balanceAfterPesewas,
    counterpartyName,
    counterpartyId,
    reference,
    providerTxnId,
    occurredAt,
  );

  /// Privacy-safe string representation omitting counterparty, reference, IDs,
  /// and monetary amounts.
  @override
  String toString() =>
      'ParsedTransaction(type: ${type.name}, direction: ${direction.name}, occurredAt: $occurredAt)';
}

/// Outcome of attempting to parse a provider SMS message.
sealed class ParseResult {
  const ParseResult();
}

/// Message matched a supported transaction template.
final class Parsed extends ParseResult {
  final ParsedTransaction txn;

  const Parsed(this.txn);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Parsed && other.txn == txn);

  @override
  int get hashCode => Object.hash(Parsed, txn);

  @override
  String toString() => 'Parsed($txn)';
}

/// The provider undid an earlier payment. It moves no money of its own: the
/// payment it names should stop counting.
final class Reversal extends ParseResult {
  final String providerTxnId;
  final int amountPesewas;

  const Reversal({required this.providerTxnId, required this.amountPesewas});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Reversal &&
          other.providerTxnId == providerTxnId &&
          other.amountPesewas == amountPesewas);

  @override
  int get hashCode => Object.hash(Reversal, providerTxnId, amountPesewas);

  /// Privacy-safe: leaves out the id and the amount.
  @override
  String toString() => 'Reversal()';
}

/// Message was explicitly classified as non-transactional (e.g. OTP, promo,
/// or failed transaction).
final class NotATransaction extends ParseResult {
  final String reason;

  const NotATransaction(this.reason);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NotATransaction && other.reason == reason);

  @override
  int get hashCode => Object.hash(NotATransaction, reason);

  @override
  String toString() => 'NotATransaction(reason: $reason)';
}

/// Message came from a known sender but did not match any known template.
final class Unrecognised extends ParseResult {
  const Unrecognised();

  @override
  bool operator ==(Object other) => other is Unrecognised;

  @override
  int get hashCode => (Unrecognised).hashCode;

  @override
  String toString() => 'Unrecognised()';
}

/// Contract for provider-specific SMS transaction parsers.
abstract interface class MessageParser {
  Provider get provider;
  int get version;
  bool accepts(String sender);
  ParseResult parse(String sender, String body, int receivedAt);
}
