import 'models.dart';

/// Resolves an SMS sender address to the first matching [MessageParser].
class ParserRegistry {
  final List<MessageParser> _parsers;

  const ParserRegistry(List<MessageParser> parsers) : _parsers = parsers;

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
