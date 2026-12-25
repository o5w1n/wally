import 'dart:convert';
import 'dart:io';

import 'package:wally_parser/wally_parser.dart';

class MomoFixture {
  final String relativePath;
  final String folderName;
  final String sender;
  final int receivedAt;
  final String body;
  final ParseResult expected;
  final Direction? expectedDirection;

  const MomoFixture({
    required this.relativePath,
    required this.folderName,
    required this.sender,
    required this.receivedAt,
    required this.body,
    required this.expected,
    required this.expectedDirection,
  });
}

const Map<String, TransactionType> _typeByWireName = <String, TransactionType>{
  'TRANSFER_IN': TransactionType.transferIn,
  'BANK_TRANSFER_IN': TransactionType.bankTransferIn,
  'INTEREST': TransactionType.interest,
  'TRANSFER_OUT': TransactionType.transferOut,
  'BANK_TRANSFER_OUT': TransactionType.bankTransferOut,
  'AIRTIME_DATA': TransactionType.airtimeData,
  'BILL_PAYMENT': TransactionType.billPayment,
  'CASH_OUT': TransactionType.cashOut,
  'CASH_IN': TransactionType.cashIn,
};

const Map<String, Direction> _directionByWireName = <String, Direction>{
  'IN': Direction.inflow,
  'OUT': Direction.outflow,
};

Directory _resolveMomoFixturesDir() {
  final local = Directory('test/fixtures/momo');
  if (local.existsSync()) {
    return local;
  }
  final fromRepoRoot = Directory('packages/wally_parser/test/fixtures/momo');
  if (fromRepoRoot.existsSync()) {
    return fromRepoRoot;
  }
  throw StateError('Could not locate test/fixtures/momo directory.');
}

String _relativeForwardSlashPath(String rootPath, String filePath) {
  final normalizedRoot = rootPath.replaceAll(r'\', '/');
  final normalizedFile = filePath.replaceAll(r'\', '/');
  final prefix = normalizedRoot.endsWith('/')
      ? normalizedRoot
      : '$normalizedRoot/';
  if (!normalizedFile.startsWith(prefix)) {
    throw StateError('Unexpected fixture path outside root.');
  }
  return normalizedFile.substring(prefix.length);
}

List<MomoFixture> loadMomoFixtures() {
  final rootDir = _resolveMomoFixturesDir();
  final txtFiles =
      rootDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.toLowerCase().endsWith('.txt'))
          .toList()
        ..sort((a, b) {
          final relA = _relativeForwardSlashPath(rootDir.path, a.path);
          final relB = _relativeForwardSlashPath(rootDir.path, b.path);
          return relA.compareTo(relB);
        });

  final fixtures = <MomoFixture>[];
  for (final txtFile in txtFiles) {
    final relativePath = _relativeForwardSlashPath(rootDir.path, txtFile.path);
    final folderName = relativePath.split('/').first;
    final jsonPath =
        '${txtFile.path.substring(0, txtFile.path.length - 4)}.json';
    final jsonFile = File(jsonPath);
    if (!jsonFile.existsSync()) {
      throw StateError('Missing companion JSON for fixture $relativePath.');
    }

    final decoded = jsonDecode(jsonFile.readAsStringSync());
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('Invalid JSON object in $relativePath.');
    }

    final sender = decoded['sender'] as String;
    final receivedAt = (decoded['receivedAt'] as num).toInt();
    final expectedMap = decoded['expected'] as Map<String, dynamic>;
    final resultKind = expectedMap['result'] as String;

    late final ParseResult expected;
    Direction? expectedDirection;

    switch (resultKind) {
      case 'Parsed':
        final typeWire = expectedMap['type'] as String;
        final directionWire = expectedMap['direction'] as String;
        final type = _typeByWireName[typeWire];
        final direction = _directionByWireName[directionWire];
        if (type == null) {
          throw FormatException(
            'Unknown TransactionType "$typeWire" in $relativePath.',
          );
        }
        if (direction == null) {
          throw FormatException(
            'Unknown Direction "$directionWire" in $relativePath.',
          );
        }
        expectedDirection = direction;
        expected = Parsed(
          ParsedTransaction(
            type: type,
            amountPesewas: (expectedMap['amountPesewas'] as num).toInt(),
            feePesewas: (expectedMap['feePesewas'] as num?)?.toInt(),
            taxPesewas: (expectedMap['taxPesewas'] as num?)?.toInt(),
            balanceAfterPesewas: (expectedMap['balanceAfterPesewas'] as num?)
                ?.toInt(),
            counterpartyName: expectedMap['counterpartyName'] as String?,
            counterpartyId: expectedMap['counterpartyId'] as String?,
            reference: expectedMap['reference'] as String?,
            providerTxnId: expectedMap['providerTxnId'] as String?,
            occurredAt: (expectedMap['occurredAt'] as num).toInt(),
          ),
        );
      case 'Reversal':
        expected = Reversal(
          providerTxnId: expectedMap['providerTxnId'] as String,
          amountPesewas: (expectedMap['amountPesewas'] as num).toInt(),
        );
      case 'Unrecognised':
        expected = const Unrecognised();
      case 'NotATransaction':
        expected = NotATransaction(expectedMap['reason'] as String);
      default:
        throw FormatException(
          'Unknown ParseResult "$resultKind" in $relativePath.',
        );
    }

    fixtures.add(
      MomoFixture(
        relativePath: relativePath,
        folderName: folderName,
        sender: sender,
        receivedAt: receivedAt,
        body: txtFile.readAsStringSync(),
        expected: expected,
        expectedDirection: expectedDirection,
      ),
    );
  }

  return fixtures;
}
