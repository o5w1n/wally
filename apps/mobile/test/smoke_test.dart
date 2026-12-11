import 'package:flutter_test/flutter_test.dart';
import 'package:wally_mobile/core/logger.dart';
import 'package:wally_parser/wally_parser.dart';

void main() {
  test('parser package is linked and WallyLogger is callable', () {
    expect(wallyParserReady, isTrue);
    expect(() => WallyLogger.info('smoke', 'ready'), returnsNormally);
  });
}
