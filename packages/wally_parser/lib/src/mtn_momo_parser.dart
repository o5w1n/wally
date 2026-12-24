import 'models.dart';
import 'money.dart';

/// Parser for MTN Mobile Money Ghana SMS notifications (`MobileMoney`).
class MtnMomoParser implements MessageParser {
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _promoFooterPattern = RegExp(
    r'\s*Download the MoMo App\b.*$',
    caseSensitive: false,
  );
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
    r'Fee was GHS\s*(?<fee>[\d,]+\.\d{2}) '
    r'Tax was (?:GHS\s*)?(?<tax>(?:[\d,]+(?:\.\d{1,2})?|-))\. '
    r'Financial Transaction Id: (?<id>\d+)\. '
    r'External Transaction Id: .*\.?$',
  );

  static final RegExp _billPaymentV2Pattern = RegExp(
    r'^Your payment of GHS (?<amt>[\d,]+\.\d{2}) to (?<name>.+?) '
    r'has been completed at (?<at>\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})\. '
    r'Your new balance: GHS (?<bal>[\d,]+\.\d{2})\. '
    r'Fee was GHS\s*(?<fee>[\d,]+\.\d{2}) '
    r'Tax was (?:GHS\s*)?(?<tax>(?:[\d,]+(?:\.\d{1,2})?|-))\. '
    r'Reference: (?<ref>.*?)\. '
    r'Financial Transaction Id: (?<id>\d+)\. '
    r'External Transaction Id: .*\.?$',
  );

  static final RegExp _paymentMadePattern = RegExp(
    r'^Payment made for GHS (?<amt>[\d,]+\.\d{2}) to (?<name>.+?)\.? '
    r'Current Balance: GHS (?<bal>[\d,]+\.\d{2})\s*\. '
    r'Available Balance: GHS [\d,]+\.\d{2}\. '
    r'Reference: (?<ref>.*?)\. '
    r'Transaction ID: (?<id>\d+)\. '
    r'Fee charged: GHS\s*(?<fee>[\d,]+\.\d{2}) '
    r'(?:TAX|Tax) charged: (?:GHS\s*)?(?<tax>(?:[\d,]+(?:\.\d{1,2})?|-))\.$',
  );

  static final RegExp _cashOutPattern = RegExp(
    r'^Cash Out made for GHS (?<amt>[\d,]+\.\d{2}) to (?<name>.+?)\. '
    r'Current Balance: GHS (?<bal>[\d,]+\.\d{2}) '
    r'Available Balance: GHS [\d,]+\.\d{2}\. '
    r'Transaction ID: (?<id>\d+)\. '
    r'Fee charged: GHS (?<fee>[\d,]+\.\d{2}) '
    r'TAX charged: GHS (?<tax>[\d,]+\.\d{2})\.$',
  );

  /// 2026 layout (fixture cash_out/003): no Available Balance or tax line,
  /// a fee disclaimer, and the fee at the end.
  static final RegExp _cashOutV2Pattern = RegExp(
    r'^Cash Out made for GHS\s*(?<amt>[\d,]+\.\d{2}) to (?<name>.+?)\. '
    r'Current Balance: GHS\s*(?<bal>[\d,]+\.\d{2}) '
    r'Financial Transaction Id: (?<id>\d+)\. '
    r'Cash-out fee is charged automatically from your MTN MoMo wallet\. '
    r'Please do not pay any fees to the Agent\. '
    r'Thank you for using MTN MobileMoney\. '
    r'Fee charged: GHS\s*(?<fee>[\d,]+\.\d{2})\.$',
  );

  /// December 2026 "Payment for" layout (fixtures airtime_data/044,
  /// bill_payment/002, bank_transfer_out/002). The full stops around the
  /// balance vary between messages.
  static final RegExp _paymentForPattern = RegExp(
    r'^Payment for GHS\s*(?<amt>[\d,]+\.\d{2}) to '
    r'(?<name>.+?)\s*\.{1,2}\s*'
    r'Current Balance: GHS\s*(?<bal>[\d,]+\.\d{2})\s*\.?\s*'
    r'Transaction Id: (?<id>\d+)\. '
    r'Fee charged: GHS\s*(?<fee>[\d,]+\.\d{2}),\s*'
    r'Tax Charged (?:GHS\s*)?(?<tax>(?:[\d,]+(?:\.\d{1,2})?|-))\.?$',
  );

  /// Cash deposited with an agent (fixture cash_in/001). The advice after the
  /// fee is not matched, because the sample came with those words masked.
  static final RegExp _cashInPattern = RegExp(
    r'^Cash In received for GHS\s*(?<amt>[\d,]+(?:\.\d{1,2})?) '
    r'from (?<name>.+?)\s*\. '
    r'Current Balance GHS\s*(?<bal>[\d,]+(?:\.\d{1,2})?)\s*\.?\s*'
    r'Available Balance GHS\s*[\d,]+(?:\.\d{1,2})?\s*\. '
    r'Transaction ID: (?<id>\d+)\. '
    r'Fee charged: GHS\s*(?<fee>[\d,]+(?:\.\d{1,2})?)\.(?: .*)?$',
    caseSensitive: false,
  );

  /// A payment MTN undid (fixture reversal/001). The id is taken to be the
  /// original payment's: the tester got no separate alert for the payment.
  static final RegExp _reversalPattern = RegExp(
    r'^Y.ello Valued Customer, the transfer of '
    r'GHS\s*(?<amt>[\d,]+(?:\.\d{1,2})?) to .+? has been reversed '
    r'on \d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2} '
    r'with transaction ID: (?<id>\d+)\. '
    r'Your new balance is GHS\s*[\d,]+(?:\.\d{1,2})?\. '
    r'Transaction fee is GHS\s*[\d,]+(?:\.\d{1,2})?\.?$',
    caseSensitive: false,
  );

  /// A second notice about a reversal. It states no amount, so there is
  /// nothing to record.
  static final RegExp _reversalNoticePattern = RegExp(
    r'^Your .+ was reversed\. TRANSACTION FEE IS 0\.?$',
    caseSensitive: false,
  );

  /// A service notice that links to an MTN page about the user's wallet.
  static final RegExp _noticePattern = RegExp(
    r'\byour wallet\b.*\bplease click here: https?://mtn\.',
    caseSensitive: false,
  );
  static final RegExp _moneyOrIdPattern = RegExp(
    r'\b(?:GHS|GHC)\b|GH[₵¢]|\btransaction\s+id\b',
    caseSensitive: false,
  );

  static final RegExp _bankPayeePattern = RegExp(
    r'\bBank\b',
    caseSensitive: false,
  );

  static const Set<String> _airtimeDataPayees = <String>{
    'MTN AIRTIME',
    'MTN BUNDLE',
  };

  const MtnMomoParser();

  @override
  Provider get provider => Provider.mtnMomo;

  @override
  int get version => 6;

  @override
  bool accepts(String sender) => sender.toLowerCase() == 'mobilemoney';

  @override
  ParseResult parse(String sender, String body, int receivedAt) {
    final normalized = body.trim().replaceAll(_whitespacePattern, ' ');
    final bodyForMatch = normalized
        .replaceFirst(_promoFooterPattern, '')
        .trimRight();

    final receivedMatch = _receivedPattern.firstMatch(bodyForMatch);
    if (receivedMatch != null) {
      return _parseReceived(receivedMatch, receivedAt);
    }

    final billMatch =
        _billPaymentPattern.firstMatch(bodyForMatch) ??
        _billPaymentV2Pattern.firstMatch(bodyForMatch);
    if (billMatch != null) {
      return _parseBillPayment(billMatch);
    }

    final paymentMadeMatch = _paymentMadePattern.firstMatch(bodyForMatch);
    if (paymentMadeMatch != null) {
      return _parsePaymentMade(paymentMadeMatch, receivedAt);
    }

    final paymentForMatch = _paymentForPattern.firstMatch(bodyForMatch);
    if (paymentForMatch != null) {
      return _parsePaymentFor(paymentForMatch, receivedAt);
    }

    final cashInMatch = _cashInPattern.firstMatch(bodyForMatch);
    if (cashInMatch != null) {
      return _parseCashIn(cashInMatch, receivedAt);
    }

    final cashOutMatch =
        _cashOutPattern.firstMatch(bodyForMatch) ??
        _cashOutV2Pattern.firstMatch(bodyForMatch);
    if (cashOutMatch != null) {
      return _parseCashOut(cashOutMatch, receivedAt);
    }

    final reversalMatch = _reversalPattern.firstMatch(bodyForMatch);
    if (reversalMatch != null) {
      final amountPesewas = Money.tryParsePesewas(
        reversalMatch.namedGroup('amt')!,
      );
      if (amountPesewas == null) return const Unrecognised();
      return Reversal(
        providerTxnId: reversalMatch.namedGroup('id')!,
        amountPesewas: amountPesewas,
      );
    }

    if ((_noticePattern.hasMatch(normalized) ||
            _reversalNoticePattern.hasMatch(bodyForMatch)) &&
        !_moneyOrIdPattern.hasMatch(normalized)) {
      return const NotATransaction('notice');
    }

    return const Unrecognised();
  }

  static ParseResult _parseReceived(RegExpMatch match, int receivedAt) {
    final amountPesewas = Money.tryParsePesewas(match.namedGroup('amt')!);
    final feePesewas = Money.tryParsePesewas(match.namedGroup('fee')!);
    final balanceAfterPesewas = Money.tryParsePesewas(match.namedGroup('bal')!);
    if (amountPesewas == null ||
        feePesewas == null ||
        balanceAfterPesewas == null) {
      return const Unrecognised();
    }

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
        amountPesewas: amountPesewas,
        feePesewas: feePesewas,
        taxPesewas: null,
        balanceAfterPesewas: balanceAfterPesewas,
        counterpartyName: name,
        counterpartyId: null,
        reference: _normalizeReference(rawRef),
        providerTxnId: match.namedGroup('id')!,
        occurredAt: receivedAt,
      ),
    );
  }

  static ParseResult _parseBillPayment(RegExpMatch match) {
    final amountPesewas = Money.tryParsePesewas(match.namedGroup('amt')!);
    final feePesewas = Money.tryParsePesewas(match.namedGroup('fee')!);
    final taxPesewas = _parseTaxPesewas(match.namedGroup('tax')!);
    final balanceAfterPesewas = Money.tryParsePesewas(match.namedGroup('bal')!);
    final occurredAt = _parseUtcTimestamp(match.namedGroup('at')!);
    if (amountPesewas == null ||
        feePesewas == null ||
        taxPesewas == null ||
        balanceAfterPesewas == null ||
        occurredAt == null) {
      return const Unrecognised();
    }

    final name = match.namedGroup('name')!.trim();
    final type = _airtimeDataPayees.contains(name)
        ? TransactionType.airtimeData
        : TransactionType.billPayment;

    return Parsed(
      ParsedTransaction(
        type: type,
        amountPesewas: amountPesewas,
        feePesewas: feePesewas,
        taxPesewas: taxPesewas,
        balanceAfterPesewas: balanceAfterPesewas,
        counterpartyName: name,
        counterpartyId: null,
        reference: _normalizeReference(match.namedGroup('ref')!),
        providerTxnId: match.namedGroup('id')!,
        occurredAt: occurredAt,
      ),
    );
  }

  static ParseResult _parsePaymentMade(RegExpMatch match, int receivedAt) {
    final amountPesewas = Money.tryParsePesewas(match.namedGroup('amt')!);
    final feePesewas = Money.tryParsePesewas(match.namedGroup('fee')!);
    final taxPesewas = _parseTaxPesewas(match.namedGroup('tax')!);
    final balanceAfterPesewas = Money.tryParsePesewas(match.namedGroup('bal')!);
    if (amountPesewas == null ||
        feePesewas == null ||
        taxPesewas == null ||
        balanceAfterPesewas == null) {
      return const Unrecognised();
    }

    final name = match.namedGroup('name')!.trim();
    final type = name.endsWith('@mmibkpush')
        ? TransactionType.bankTransferOut
        : TransactionType.transferOut;

    return Parsed(
      ParsedTransaction(
        type: type,
        amountPesewas: amountPesewas,
        feePesewas: feePesewas,
        taxPesewas: taxPesewas,
        balanceAfterPesewas: balanceAfterPesewas,
        counterpartyName: name,
        counterpartyId: null,
        reference: _normalizeReference(match.namedGroup('ref')!),
        providerTxnId: match.namedGroup('id')!,
        occurredAt: receivedAt,
      ),
    );
  }

  static ParseResult _parsePaymentFor(RegExpMatch match, int receivedAt) {
    final amountPesewas = Money.tryParsePesewas(match.namedGroup('amt')!);
    final feePesewas = Money.tryParsePesewas(match.namedGroup('fee')!);
    final taxPesewas = _parseTaxPesewas(match.namedGroup('tax')!);
    final balanceAfterPesewas = Money.tryParsePesewas(match.namedGroup('bal')!);
    if (amountPesewas == null ||
        feePesewas == null ||
        taxPesewas == null ||
        balanceAfterPesewas == null) {
      return const Unrecognised();
    }

    final name = match.namedGroup('name')!.trim();
    return Parsed(
      ParsedTransaction(
        type: _typeForPayee(name),
        amountPesewas: amountPesewas,
        feePesewas: feePesewas,
        taxPesewas: taxPesewas,
        balanceAfterPesewas: balanceAfterPesewas,
        counterpartyName: name,
        counterpartyId: null,
        reference: null,
        providerTxnId: match.namedGroup('id')!,
        occurredAt: receivedAt,
      ),
    );
  }

  /// An unknown payee is a transfer out, which lands in To sort: the layout
  /// doesn't say what the payment was for.
  static TransactionType _typeForPayee(String name) {
    if (_airtimeDataPayees.contains(name)) return TransactionType.airtimeData;
    if (name.toLowerCase() == 'bills.inv') return TransactionType.billPayment;
    if (_bankPayeePattern.hasMatch(name)) {
      return TransactionType.bankTransferOut;
    }
    return TransactionType.transferOut;
  }

  static ParseResult _parseCashIn(RegExpMatch match, int receivedAt) {
    final amountPesewas = Money.tryParsePesewas(match.namedGroup('amt')!);
    final feePesewas = Money.tryParsePesewas(match.namedGroup('fee')!);
    final balanceAfterPesewas = Money.tryParsePesewas(match.namedGroup('bal')!);
    if (amountPesewas == null ||
        feePesewas == null ||
        balanceAfterPesewas == null) {
      return const Unrecognised();
    }

    return Parsed(
      ParsedTransaction(
        type: TransactionType.cashIn,
        amountPesewas: amountPesewas,
        feePesewas: feePesewas,
        taxPesewas: null,
        balanceAfterPesewas: balanceAfterPesewas,
        counterpartyName: match.namedGroup('name')!.trim(),
        counterpartyId: null,
        reference: null,
        providerTxnId: match.namedGroup('id')!,
        occurredAt: receivedAt,
      ),
    );
  }

  static ParseResult _parseCashOut(RegExpMatch match, int receivedAt) {
    final amountPesewas = Money.tryParsePesewas(match.namedGroup('amt')!);
    final feePesewas = Money.tryParsePesewas(match.namedGroup('fee')!);
    // The 2026 layout states no tax, so it stays unknown rather than zero.
    final hasTax = match.groupNames.contains('tax');
    final taxPesewas = hasTax
        ? _parseTaxPesewas(match.namedGroup('tax')!)
        : null;
    final balanceAfterPesewas = Money.tryParsePesewas(match.namedGroup('bal')!);
    if (amountPesewas == null ||
        feePesewas == null ||
        (hasTax && taxPesewas == null) ||
        balanceAfterPesewas == null) {
      return const Unrecognised();
    }

    return Parsed(
      ParsedTransaction(
        type: TransactionType.cashOut,
        amountPesewas: amountPesewas,
        feePesewas: feePesewas,
        taxPesewas: taxPesewas,
        balanceAfterPesewas: balanceAfterPesewas,
        counterpartyName: match.namedGroup('name')!.trim(),
        counterpartyId: null,
        reference: null,
        providerTxnId: match.namedGroup('id')!,
        occurredAt: receivedAt,
      ),
    );
  }

  static int? _parseTaxPesewas(String raw) {
    final trimmed = raw.trim();
    if (trimmed == '-') return 0;
    return Money.tryParsePesewas(trimmed);
  }

  static String? _normalizeReference(String raw) {
    final trimmed = raw.trim();
    return (trimmed.isEmpty || trimmed == '-') ? null : trimmed;
  }

  // MTN Ghana timestamps in BILL_PAYMENT SMS are local Africa/Accra time
  // (UTC+0, no DST), which maps directly to DateTime.utc.
  static int? _parseUtcTimestamp(String raw) {
    final year = int.tryParse(raw.substring(0, 4));
    final month = int.tryParse(raw.substring(5, 7));
    final day = int.tryParse(raw.substring(8, 10));
    final hour = int.tryParse(raw.substring(11, 13));
    final minute = int.tryParse(raw.substring(14, 16));
    final second = int.tryParse(raw.substring(17, 19));
    if (year == null ||
        month == null ||
        day == null ||
        hour == null ||
        minute == null ||
        second == null) {
      return null;
    }

    final dt = DateTime.utc(year, month, day, hour, minute, second);
    if (dt.year != year ||
        dt.month != month ||
        dt.day != day ||
        dt.hour != hour ||
        dt.minute != minute ||
        dt.second != second) {
      return null;
    }

    return dt.millisecondsSinceEpoch;
  }
}
