import 'models.dart';
import 'mtn_momo_parser.dart';

/// Resolves an SMS sender address to the first matching [MessageParser].
class ParserRegistry {
  final List<MessageParser> _parsers;

  const ParserRegistry(List<MessageParser> parsers) : _parsers = parsers;

  /// Creates a registry preconfigured with the built-in MTN MoMo parser.
  factory ParserRegistry.mtnMomo() => const ParserRegistry([MtnMomoParser()]);

  /// Returns the first parser in registration order where `accepts(sender)` is
  /// `true`, or `null` if no parser handles [sender].
  MessageParser? parserFor(String sender) {
    for (final parser in _parsers) {
      if (parser.accepts(sender)) {
        return parser;
      }
    }
    return null;
  }
}
