import 'package:test/test.dart';
import 'package:wally_parser/wally_parser.dart';

void main() {
  test('wally_parser package exports readiness constant', () {
    expect(wallyParserReady, isTrue);
  });
}
