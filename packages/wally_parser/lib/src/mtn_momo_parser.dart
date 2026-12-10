import 'models.dart';
import 'money.dart';

/// Parser for MTN Mobile Money Ghana SMS notifications (`MobileMoney`).
class MtnMomoParser implements MessageParser {
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _bankReferencePattern = RegExp(
    r'\bfrom .*\bBank\b',
    caseSensitive: false,
  );

  static final RegExp _receivedPattern = RegExp(
    r'^Payment received for GHS (?<amt>[\d,]+\.\d{2}) from (?<name>.+?) '
    r'Current Balance: GHS (?<bal>[\d,]+\.\d{2}) \. '
    r'Available Balance: GHS [\d,]+\.\d{2}\. '
    r'Reference: (?<ref>.*?)\. '
    r'Transaction ID: (?<id>\d+)\. '
    r'TRANSACTION FEE: (?<fee>[\d,]+\.\d{2})$',
  );

  static final RegExp _billPaymentPattern = RegExp(
    r'^Your payment of GHS (?<amt>[\d,]+\.\d{2}) to (?<name>.+?) '
    r'has been completed at (?<at>\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})\. '
    r'Reference: (?<ref>.*?)\. '
    r'Your new balance: GHS (?<bal>[\d,]+\.\d{2})\. '
    r'Fee was GHS (?<fee>[\d,]+\.\d{2}) '
    r'Tax was GHS (?<tax>[\d,]+\.\d{2})\. '
    r'Financial Transaction Id: (?<id>\d+)\. '
    r'External Transaction Id: .*\.$',
  );

  static final RegExp _paymentMadePattern = RegExp(
    r'^Payment made for GHS (?<amt>[\d,]+\.\d{2}) to (?<name>.+?)\. '
    r'Current Balance: GHS (?<bal>[\d,]+\.\d{2})\. '
    r'Available Balance: GHS [\d,]+\.\d{2}\. '
    r'Reference: (?<ref>.*?)\. '
    r'Transaction ID: (?<id>\d+)\. '
    r'Fee charged: GHS (?<fee>[\d,]+\.\d{2}) '
    r'TAX charged: GHS (?<tax>[\d,]+\.\d{2})\.$',
  );

  static final RegExp _cashOutPattern = RegExp(
    r'^Cash Out made for GHS (?<amt>[\d,]+\.\d{2}) to (?<name>.+?)\. '
    r'Current Balance: GHS (?<bal>[\d,]+\.\d{2}) '
    r'Available Balance: GHS [\d,]+\.\d{2}\. '
    r'Transaction ID: (?<id>\d+)\. '
    r'Fee charged: GHS (?<fee>[\d,]+\.\d{2}) '
    r'TAX charged: GHS (?<tax>[\d,]+\.\d{2})\.$',
  );

  static const Set<String> _airtimeDataPayees = <String>{
    'MTN AIRTIME',
    'MTN BUNDLE',
  };

  const MtnMomoParser();

  @override
  Provider get provider => Provider.mtnMomo;

  @override
  int get version => 1;

  @override
  bool accepts(String sender) => sender.toLowerCase() == 'mobilemoney';

  @override
  ParseResult parse(String sender, String body, int receivedAt) {
    final normalized = body.trim().replaceAll(_whitespacePattern, ' ');

    final receivedMatch = _receivedPattern.firstMatch(normalized);
    if (receivedMatch != null) {
      return _parseReceived(receivedMatch, receivedAt);
    }

    final billMatch = _billPaymentPattern.firstMatch(normalized);
    if (billMatch != null) {
      return _parseBillPayment(billMatch);
    }

    final paymentMadeMatch = _paymentMadePattern.firstMatch(normalized);
    if (paymentMadeMatch != null) {
      return _parsePaymentMade(paymentMadeMatch, receivedAt);
    }

    final cashOutMatch = _cashOutPattern.firstMatch(normalized);
    if (cashOutMatch != null) {
      return _parseCashOut(cashOutMatch, receivedAt);
    }

    return const Unrecognised();
  }

  static ParseResult _parseReceived(RegExpMatch match, int receivedAt) {
    final name = match.namedGroup('name')!.trim();
    final rawRef = match.namedGroup('ref')!;
    final type = name == 'Interest Payments'
        ? TransactionType.interest
        : _bankReferencePattern.hasMatch(rawRef)
        ? TransactionType.bankTransferIn
        : TransactionType.transferIn;

    return Parsed(
      ParsedTransaction(
        type: type,
        amountPesewas: Money.parsePesewas(match.namedGroup('amt')!),
        feePesewas: Money.parsePesewas(match.namedGroup('fee')!),
        taxPesewas: null,
        balanceAfterPesewas: Money.parsePesewas(match.namedGroup('bal')!),
        counterpartyName: name,
        counterpartyId: null,
        reference: _normalizeReference(rawRef),
        providerTxnId: match.namedGroup('id')!,
        occurredAt: receivedAt,
      ),
    );
  }

  static ParseResult _parseBillPayment(RegExpMatch match) {
    final name = match.namedGroup('name')!.trim();
    final type = _airtimeDataPayees.contains(name)
        ? TransactionType.airtimeData
        : TransactionType.billPayment;

    return Parsed(
      ParsedTransaction(
        type: type,
        amountPesewas: Money.parsePesewas(match.namedGroup('amt')!),
        feePesewas: Money.parsePesewas(match.namedGroup('fee')!),
        taxPesewas: Money.parsePesewas(match.namedGroup('tax')!),
        balanceAfterPesewas: Money.parsePesewas(match.namedGroup('bal')!),
        counterpartyName: name,
        counterpartyId: null,
        reference: _normalizeReference(match.namedGroup('ref')!),
        providerTxnId: match.namedGroup('id')!,
        occurredAt: _parseUtcTimestamp(match.namedGroup('at')!),
      ),
    );
  }

  static ParseResult _parsePaymentMade(RegExpMatch match, int receivedAt) {
    final name = match.namedGroup('name')!.trim();
    final type = name.endsWith('@mmibkpush')
        ? TransactionType.bankTransferOut
        : TransactionType.transferOut;

    return Parsed(
      ParsedTransaction(
        type: type,
        amountPesewas: Money.parsePesewas(match.namedGroup('amt')!),
        feePesewas: Money.parsePesewas(match.namedGroup('fee')!),
        taxPesewas: Money.parsePesewas(match.namedGroup('tax')!),
        balanceAfterPesewas: Money.parsePesewas(match.namedGroup('bal')!),
        counterpartyName: name,
        counterpartyId: null,
        reference: _normalizeReference(match.namedGroup('ref')!),
        providerTxnId: match.namedGroup('id')!,
        occurredAt: receivedAt,
      ),
    );
  }

  static ParseResult _parseCashOut(RegExpMatch match, int receivedAt) {
    return Parsed(
      ParsedTransaction(
        type: TransactionType.cashOut,
        amountPesewas: Money.parsePesewas(match.namedGroup('amt')!),
        feePesewas: Money.parsePesewas(match.namedGroup('fee')!),
        taxPesewas: Money.parsePesewas(match.namedGroup('tax')!),
        balanceAfterPesewas: Money.parsePesewas(match.namedGroup('bal')!),
        counterpartyName: match.namedGroup('name')!.trim(),
        counterpartyId: null,
        reference: null,
        providerTxnId: match.namedGroup('id')!,
        occurredAt: receivedAt,
      ),
    );
  }

  static String? _normalizeReference(String raw) {
    final trimmed = raw.trim();
    return (trimmed.isEmpty || trimmed == '-') ? null : trimmed;
  }

  // MTN Ghana timestamps in BILL_PAYMENT SMS are local Africa/Accra time
  // (UTC+0, no DST), which maps directly to DateTime.utc.
  static int _parseUtcTimestamp(String raw) {
    final year = int.parse(raw.substring(0, 4));
    final month = int.parse(raw.substring(5, 7));
    final day = int.parse(raw.substring(8, 10));
    final hour = int.parse(raw.substring(11, 13));
    final minute = int.parse(raw.substring(14, 16));
    final second = int.parse(raw.substring(17, 19));
    return DateTime.utc(
      year,
      month,
      day,
      hour,
      minute,
      second,
    ).millisecondsSinceEpoch;
  }
}
