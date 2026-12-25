import 'models.dart';
import 'money.dart';

/// Starting values for a message Wally can't read, offered to the user to
/// check. These are never saved without the user confirming them, so they are
/// not a parser template.
class AlertHints {
  const AlertHints._({
    required this.amountPesewas,
    required this.direction,
    required this.isAirtimeOrData,
  });

  /// The first amount that isn't labelled a balance, fee or tax.
  final int? amountPesewas;
  final Direction direction;
  final bool isAirtimeOrData;

  static final RegExp _amount = RegExp(
    r'\b(?:GHS|GHC|GH₵)\s*(\d[\d,]*(?:\.\d{1,2})?)(?!\d)',
    caseSensitive: false,
  );
  static final RegExp _otherAmountLabel = RegExp(
    r'\b(?:balance|fees?|tax|charged?)\b\W*(?:(?:is|was|of)\b\W*)?$',
    caseSensitive: false,
  );
  static final RegExp _received = RegExp(
    r'\b(?:received|reversed)\b',
    caseSensitive: false,
  );
  static final RegExp _airtime = RegExp(
    r'\b(?:airtime|bundle)\b',
    caseSensitive: false,
  );

  static AlertHints of(String body) {
    int? amount;
    for (final match in _amount.allMatches(body)) {
      if (_otherAmountLabel.hasMatch(body.substring(0, match.start))) continue;
      final pesewas = Money.tryParsePesewas(match.group(1)!);
      if (pesewas == null || pesewas <= 0) continue;
      amount = pesewas;
      break;
    }
    return AlertHints._(
      amountPesewas: amount,
      direction: _received.hasMatch(body)
          ? Direction.inflow
          : Direction.outflow,
      isAirtimeOrData: _airtime.hasMatch(body),
    );
  }
}
