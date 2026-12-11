# wally_parser

Pure-Dart SMS parsing, redaction, currency utilities, and offline quick-log parsing for Wally.

## Features

- **MTN MoMo SMS parsing (`MtnMomoParser`)**: Parses MTN Mobile Money Ghana SMS notifications into structured `ParsedTransaction` models across transfer, cash-out, bill payment, airtime/data, bank transfer, and interest templates.
- **Pre-parse filtering (`OtpPromoGuard`)**: Filters OTP/PIN notices, failed transaction alerts, and promotional SMS while allowing valid completed MoMo receipts.
- **Integer-pesewa money utilities (`Money`)**: Exact `int` pesewas parsing and `GH₵` formatting without floating-point arithmetic.
- **On-device redaction (`AlertRedactor`)**: Strips phone numbers, monetary amounts, references, and transaction IDs before diagnostics or external sharing.
- **Offline quick-log parser (`QuickLogParser`)**: Converts short free-text expense/income notes into `QuickLogDraft` entries.

## Usage

```dart
import 'package:wally_parser/wally_parser.dart';

void main() {
  final registry = ParserRegistry.mtnMomo();
  final parser = registry.parserFor('MobileMoney');
  final draft = QuickLogParser.parse('GHS 35 waakye cash', hasCashPool: true);
}
```
