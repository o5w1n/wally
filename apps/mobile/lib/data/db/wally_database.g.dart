// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'wally_database.dart';

// ignore_for_file: type=lint
class $RawMessagesTable extends RawMessages
    with TableInfo<$RawMessagesTable, RawMessage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RawMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _smsIdMeta = const VerificationMeta('smsId');
  @override
  late final GeneratedColumn<int> smsId = GeneratedColumn<int>(
    'sms_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _senderMeta = const VerificationMeta('sender');
  @override
  late final GeneratedColumn<String> sender = GeneratedColumn<String>(
    'sender',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyHashMeta = const VerificationMeta(
    'bodyHash',
  );
  @override
  late final GeneratedColumn<String> bodyHash = GeneratedColumn<String>(
    'body_hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _receivedAtMeta = const VerificationMeta(
    'receivedAt',
  );
  @override
  late final GeneratedColumn<int> receivedAt = GeneratedColumn<int>(
    'received_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ParseStatus, String> parseStatus =
      GeneratedColumn<String>(
        'parse_status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ParseStatus>($RawMessagesTable.$converterparseStatus);
  static const VerificationMeta _parserVersionMeta = const VerificationMeta(
    'parserVersion',
  );
  @override
  late final GeneratedColumn<int> parserVersion = GeneratedColumn<int>(
    'parser_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _transactionIdMeta = const VerificationMeta(
    'transactionId',
  );
  @override
  late final GeneratedColumn<String> transactionId = GeneratedColumn<String>(
    'transaction_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    smsId,
    sender,
    body,
    bodyHash,
    receivedAt,
    parseStatus,
    parserVersion,
    transactionId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'raw_messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<RawMessage> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sms_id')) {
      context.handle(
        _smsIdMeta,
        smsId.isAcceptableOrUnknown(data['sms_id']!, _smsIdMeta),
      );
    }
    if (data.containsKey('sender')) {
      context.handle(
        _senderMeta,
        sender.isAcceptableOrUnknown(data['sender']!, _senderMeta),
      );
    } else if (isInserting) {
      context.missing(_senderMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('body_hash')) {
      context.handle(
        _bodyHashMeta,
        bodyHash.isAcceptableOrUnknown(data['body_hash']!, _bodyHashMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyHashMeta);
    }
    if (data.containsKey('received_at')) {
      context.handle(
        _receivedAtMeta,
        receivedAt.isAcceptableOrUnknown(data['received_at']!, _receivedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_receivedAtMeta);
    }
    if (data.containsKey('parser_version')) {
      context.handle(
        _parserVersionMeta,
        parserVersion.isAcceptableOrUnknown(
          data['parser_version']!,
          _parserVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_parserVersionMeta);
    }
    if (data.containsKey('transaction_id')) {
      context.handle(
        _transactionIdMeta,
        transactionId.isAcceptableOrUnknown(
          data['transaction_id']!,
          _transactionIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {sender, bodyHash},
  ];
  @override
  RawMessage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RawMessage(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      smsId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sms_id'],
      ),
      sender: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sender'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      bodyHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body_hash'],
      )!,
      receivedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}received_at'],
      )!,
      parseStatus: $RawMessagesTable.$converterparseStatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}parse_status'],
        )!,
      ),
      parserVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}parser_version'],
      )!,
      transactionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transaction_id'],
      ),
    );
  }

  @override
  $RawMessagesTable createAlias(String alias) {
    return $RawMessagesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ParseStatus, String, String> $converterparseStatus =
      const EnumNameConverter<ParseStatus>(ParseStatus.values);
}

class RawMessage extends DataClass implements Insertable<RawMessage> {
  final String id;
  final int? smsId;
  final String sender;
  final String body;
  final String bodyHash;
  final int receivedAt;
  final ParseStatus parseStatus;
  final int parserVersion;
  final String? transactionId;
  const RawMessage({
    required this.id,
    this.smsId,
    required this.sender,
    required this.body,
    required this.bodyHash,
    required this.receivedAt,
    required this.parseStatus,
    required this.parserVersion,
    this.transactionId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || smsId != null) {
      map['sms_id'] = Variable<int>(smsId);
    }
    map['sender'] = Variable<String>(sender);
    map['body'] = Variable<String>(body);
    map['body_hash'] = Variable<String>(bodyHash);
    map['received_at'] = Variable<int>(receivedAt);
    {
      map['parse_status'] = Variable<String>(
        $RawMessagesTable.$converterparseStatus.toSql(parseStatus),
      );
    }
    map['parser_version'] = Variable<int>(parserVersion);
    if (!nullToAbsent || transactionId != null) {
      map['transaction_id'] = Variable<String>(transactionId);
    }
    return map;
  }

  RawMessagesCompanion toCompanion(bool nullToAbsent) {
    return RawMessagesCompanion(
      id: Value(id),
      smsId: smsId == null && nullToAbsent
          ? const Value.absent()
          : Value(smsId),
      sender: Value(sender),
      body: Value(body),
      bodyHash: Value(bodyHash),
      receivedAt: Value(receivedAt),
      parseStatus: Value(parseStatus),
      parserVersion: Value(parserVersion),
      transactionId: transactionId == null && nullToAbsent
          ? const Value.absent()
          : Value(transactionId),
    );
  }

  factory RawMessage.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RawMessage(
      id: serializer.fromJson<String>(json['id']),
      smsId: serializer.fromJson<int?>(json['smsId']),
      sender: serializer.fromJson<String>(json['sender']),
      body: serializer.fromJson<String>(json['body']),
      bodyHash: serializer.fromJson<String>(json['bodyHash']),
      receivedAt: serializer.fromJson<int>(json['receivedAt']),
      parseStatus: $RawMessagesTable.$converterparseStatus.fromJson(
        serializer.fromJson<String>(json['parseStatus']),
      ),
      parserVersion: serializer.fromJson<int>(json['parserVersion']),
      transactionId: serializer.fromJson<String?>(json['transactionId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'smsId': serializer.toJson<int?>(smsId),
      'sender': serializer.toJson<String>(sender),
      'body': serializer.toJson<String>(body),
      'bodyHash': serializer.toJson<String>(bodyHash),
      'receivedAt': serializer.toJson<int>(receivedAt),
      'parseStatus': serializer.toJson<String>(
        $RawMessagesTable.$converterparseStatus.toJson(parseStatus),
      ),
      'parserVersion': serializer.toJson<int>(parserVersion),
      'transactionId': serializer.toJson<String?>(transactionId),
    };
  }

  RawMessage copyWith({
    String? id,
    Value<int?> smsId = const Value.absent(),
    String? sender,
    String? body,
    String? bodyHash,
    int? receivedAt,
    ParseStatus? parseStatus,
    int? parserVersion,
    Value<String?> transactionId = const Value.absent(),
  }) => RawMessage(
    id: id ?? this.id,
    smsId: smsId.present ? smsId.value : this.smsId,
    sender: sender ?? this.sender,
    body: body ?? this.body,
    bodyHash: bodyHash ?? this.bodyHash,
    receivedAt: receivedAt ?? this.receivedAt,
    parseStatus: parseStatus ?? this.parseStatus,
    parserVersion: parserVersion ?? this.parserVersion,
    transactionId: transactionId.present
        ? transactionId.value
        : this.transactionId,
  );
  RawMessage copyWithCompanion(RawMessagesCompanion data) {
    return RawMessage(
      id: data.id.present ? data.id.value : this.id,
      smsId: data.smsId.present ? data.smsId.value : this.smsId,
      sender: data.sender.present ? data.sender.value : this.sender,
      body: data.body.present ? data.body.value : this.body,
      bodyHash: data.bodyHash.present ? data.bodyHash.value : this.bodyHash,
      receivedAt: data.receivedAt.present
          ? data.receivedAt.value
          : this.receivedAt,
      parseStatus: data.parseStatus.present
          ? data.parseStatus.value
          : this.parseStatus,
      parserVersion: data.parserVersion.present
          ? data.parserVersion.value
          : this.parserVersion,
      transactionId: data.transactionId.present
          ? data.transactionId.value
          : this.transactionId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RawMessage(')
          ..write('id: $id, ')
          ..write('smsId: $smsId, ')
          ..write('sender: $sender, ')
          ..write('body: $body, ')
          ..write('bodyHash: $bodyHash, ')
          ..write('receivedAt: $receivedAt, ')
          ..write('parseStatus: $parseStatus, ')
          ..write('parserVersion: $parserVersion, ')
          ..write('transactionId: $transactionId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    smsId,
    sender,
    body,
    bodyHash,
    receivedAt,
    parseStatus,
    parserVersion,
    transactionId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RawMessage &&
          other.id == this.id &&
          other.smsId == this.smsId &&
          other.sender == this.sender &&
          other.body == this.body &&
          other.bodyHash == this.bodyHash &&
          other.receivedAt == this.receivedAt &&
          other.parseStatus == this.parseStatus &&
          other.parserVersion == this.parserVersion &&
          other.transactionId == this.transactionId);
}

class RawMessagesCompanion extends UpdateCompanion<RawMessage> {
  final Value<String> id;
  final Value<int?> smsId;
  final Value<String> sender;
  final Value<String> body;
  final Value<String> bodyHash;
  final Value<int> receivedAt;
  final Value<ParseStatus> parseStatus;
  final Value<int> parserVersion;
  final Value<String?> transactionId;
  final Value<int> rowid;
  const RawMessagesCompanion({
    this.id = const Value.absent(),
    this.smsId = const Value.absent(),
    this.sender = const Value.absent(),
    this.body = const Value.absent(),
    this.bodyHash = const Value.absent(),
    this.receivedAt = const Value.absent(),
    this.parseStatus = const Value.absent(),
    this.parserVersion = const Value.absent(),
    this.transactionId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RawMessagesCompanion.insert({
    required String id,
    this.smsId = const Value.absent(),
    required String sender,
    required String body,
    required String bodyHash,
    required int receivedAt,
    required ParseStatus parseStatus,
    required int parserVersion,
    this.transactionId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sender = Value(sender),
       body = Value(body),
       bodyHash = Value(bodyHash),
       receivedAt = Value(receivedAt),
       parseStatus = Value(parseStatus),
       parserVersion = Value(parserVersion);
  static Insertable<RawMessage> custom({
    Expression<String>? id,
    Expression<int>? smsId,
    Expression<String>? sender,
    Expression<String>? body,
    Expression<String>? bodyHash,
    Expression<int>? receivedAt,
    Expression<String>? parseStatus,
    Expression<int>? parserVersion,
    Expression<String>? transactionId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (smsId != null) 'sms_id': smsId,
      if (sender != null) 'sender': sender,
      if (body != null) 'body': body,
      if (bodyHash != null) 'body_hash': bodyHash,
      if (receivedAt != null) 'received_at': receivedAt,
      if (parseStatus != null) 'parse_status': parseStatus,
      if (parserVersion != null) 'parser_version': parserVersion,
      if (transactionId != null) 'transaction_id': transactionId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RawMessagesCompanion copyWith({
    Value<String>? id,
    Value<int?>? smsId,
    Value<String>? sender,
    Value<String>? body,
    Value<String>? bodyHash,
    Value<int>? receivedAt,
    Value<ParseStatus>? parseStatus,
    Value<int>? parserVersion,
    Value<String?>? transactionId,
    Value<int>? rowid,
  }) {
    return RawMessagesCompanion(
      id: id ?? this.id,
      smsId: smsId ?? this.smsId,
      sender: sender ?? this.sender,
      body: body ?? this.body,
      bodyHash: bodyHash ?? this.bodyHash,
      receivedAt: receivedAt ?? this.receivedAt,
      parseStatus: parseStatus ?? this.parseStatus,
      parserVersion: parserVersion ?? this.parserVersion,
      transactionId: transactionId ?? this.transactionId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (smsId.present) {
      map['sms_id'] = Variable<int>(smsId.value);
    }
    if (sender.present) {
      map['sender'] = Variable<String>(sender.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (bodyHash.present) {
      map['body_hash'] = Variable<String>(bodyHash.value);
    }
    if (receivedAt.present) {
      map['received_at'] = Variable<int>(receivedAt.value);
    }
    if (parseStatus.present) {
      map['parse_status'] = Variable<String>(
        $RawMessagesTable.$converterparseStatus.toSql(parseStatus.value),
      );
    }
    if (parserVersion.present) {
      map['parser_version'] = Variable<int>(parserVersion.value);
    }
    if (transactionId.present) {
      map['transaction_id'] = Variable<String>(transactionId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RawMessagesCompanion(')
          ..write('id: $id, ')
          ..write('smsId: $smsId, ')
          ..write('sender: $sender, ')
          ..write('body: $body, ')
          ..write('bodyHash: $bodyHash, ')
          ..write('receivedAt: $receivedAt, ')
          ..write('parseStatus: $parseStatus, ')
          ..write('parserVersion: $parserVersion, ')
          ..write('transactionId: $transactionId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransactionsTable extends Transactions
    with TableInfo<$TransactionsTable, Transaction> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _providerMeta = const VerificationMeta(
    'provider',
  );
  @override
  late final GeneratedColumn<String> provider = GeneratedColumn<String>(
    'provider',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _providerTxnIdMeta = const VerificationMeta(
    'providerTxnId',
  );
  @override
  late final GeneratedColumn<String> providerTxnId = GeneratedColumn<String>(
    'provider_txn_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dedupKeyMeta = const VerificationMeta(
    'dedupKey',
  );
  @override
  late final GeneratedColumn<String> dedupKey = GeneratedColumn<String>(
    'dedup_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  @override
  late final GeneratedColumnWithTypeConverter<TransactionType?, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<TransactionType?>($TransactionsTable.$convertertypen);
  @override
  late final GeneratedColumnWithTypeConverter<Direction, String> direction =
      GeneratedColumn<String>(
        'direction',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Direction>($TransactionsTable.$converterdirection);
  static const VerificationMeta _amountPesewasMeta = const VerificationMeta(
    'amountPesewas',
  );
  @override
  late final GeneratedColumn<int> amountPesewas = GeneratedColumn<int>(
    'amount_pesewas',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _feePesewasMeta = const VerificationMeta(
    'feePesewas',
  );
  @override
  late final GeneratedColumn<int> feePesewas = GeneratedColumn<int>(
    'fee_pesewas',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _taxPesewasMeta = const VerificationMeta(
    'taxPesewas',
  );
  @override
  late final GeneratedColumn<int> taxPesewas = GeneratedColumn<int>(
    'tax_pesewas',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _balanceAfterPesewasMeta =
      const VerificationMeta('balanceAfterPesewas');
  @override
  late final GeneratedColumn<int> balanceAfterPesewas = GeneratedColumn<int>(
    'balance_after_pesewas',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _counterpartyNameMeta = const VerificationMeta(
    'counterpartyName',
  );
  @override
  late final GeneratedColumn<String> counterpartyName = GeneratedColumn<String>(
    'counterparty_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _counterpartyIdMeta = const VerificationMeta(
    'counterpartyId',
  );
  @override
  late final GeneratedColumn<String> counterpartyId = GeneratedColumn<String>(
    'counterparty_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _referenceMeta = const VerificationMeta(
    'reference',
  );
  @override
  late final GeneratedColumn<String> reference = GeneratedColumn<String>(
    'reference',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<int> occurredAt = GeneratedColumn<int>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<TxnSource, String> source =
      GeneratedColumn<String>(
        'source',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<TxnSource>($TransactionsTable.$convertersource);
  static const VerificationMeta _drawFromCashPoolMeta = const VerificationMeta(
    'drawFromCashPool',
  );
  @override
  late final GeneratedColumn<bool> drawFromCashPool = GeneratedColumn<bool>(
    'draw_from_cash_pool',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("draw_from_cash_pool" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _userEditedMeta = const VerificationMeta(
    'userEdited',
  );
  @override
  late final GeneratedColumn<bool> userEdited = GeneratedColumn<bool>(
    'user_edited',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("user_edited" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _editedAtMeta = const VerificationMeta(
    'editedAt',
  );
  @override
  late final GeneratedColumn<int> editedAt = GeneratedColumn<int>(
    'edited_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    provider,
    providerTxnId,
    dedupKey,
    type,
    direction,
    amountPesewas,
    feePesewas,
    taxPesewas,
    balanceAfterPesewas,
    counterpartyName,
    counterpartyId,
    reference,
    occurredAt,
    categoryId,
    note,
    source,
    drawFromCashPool,
    userEdited,
    editedAt,
    createdAt,
    updatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(
    Insertable<Transaction> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('provider')) {
      context.handle(
        _providerMeta,
        provider.isAcceptableOrUnknown(data['provider']!, _providerMeta),
      );
    } else if (isInserting) {
      context.missing(_providerMeta);
    }
    if (data.containsKey('provider_txn_id')) {
      context.handle(
        _providerTxnIdMeta,
        providerTxnId.isAcceptableOrUnknown(
          data['provider_txn_id']!,
          _providerTxnIdMeta,
        ),
      );
    }
    if (data.containsKey('dedup_key')) {
      context.handle(
        _dedupKeyMeta,
        dedupKey.isAcceptableOrUnknown(data['dedup_key']!, _dedupKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dedupKeyMeta);
    }
    if (data.containsKey('amount_pesewas')) {
      context.handle(
        _amountPesewasMeta,
        amountPesewas.isAcceptableOrUnknown(
          data['amount_pesewas']!,
          _amountPesewasMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_amountPesewasMeta);
    }
    if (data.containsKey('fee_pesewas')) {
      context.handle(
        _feePesewasMeta,
        feePesewas.isAcceptableOrUnknown(data['fee_pesewas']!, _feePesewasMeta),
      );
    }
    if (data.containsKey('tax_pesewas')) {
      context.handle(
        _taxPesewasMeta,
        taxPesewas.isAcceptableOrUnknown(data['tax_pesewas']!, _taxPesewasMeta),
      );
    }
    if (data.containsKey('balance_after_pesewas')) {
      context.handle(
        _balanceAfterPesewasMeta,
        balanceAfterPesewas.isAcceptableOrUnknown(
          data['balance_after_pesewas']!,
          _balanceAfterPesewasMeta,
        ),
      );
    }
    if (data.containsKey('counterparty_name')) {
      context.handle(
        _counterpartyNameMeta,
        counterpartyName.isAcceptableOrUnknown(
          data['counterparty_name']!,
          _counterpartyNameMeta,
        ),
      );
    }
    if (data.containsKey('counterparty_id')) {
      context.handle(
        _counterpartyIdMeta,
        counterpartyId.isAcceptableOrUnknown(
          data['counterparty_id']!,
          _counterpartyIdMeta,
        ),
      );
    }
    if (data.containsKey('reference')) {
      context.handle(
        _referenceMeta,
        reference.isAcceptableOrUnknown(data['reference']!, _referenceMeta),
      );
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('draw_from_cash_pool')) {
      context.handle(
        _drawFromCashPoolMeta,
        drawFromCashPool.isAcceptableOrUnknown(
          data['draw_from_cash_pool']!,
          _drawFromCashPoolMeta,
        ),
      );
    }
    if (data.containsKey('user_edited')) {
      context.handle(
        _userEditedMeta,
        userEdited.isAcceptableOrUnknown(data['user_edited']!, _userEditedMeta),
      );
    }
    if (data.containsKey('edited_at')) {
      context.handle(
        _editedAtMeta,
        editedAt.isAcceptableOrUnknown(data['edited_at']!, _editedAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Transaction map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Transaction(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      provider: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}provider'],
      )!,
      providerTxnId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}provider_txn_id'],
      ),
      dedupKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dedup_key'],
      )!,
      type: $TransactionsTable.$convertertypen.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        ),
      ),
      direction: $TransactionsTable.$converterdirection.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}direction'],
        )!,
      ),
      amountPesewas: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount_pesewas'],
      )!,
      feePesewas: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fee_pesewas'],
      )!,
      taxPesewas: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tax_pesewas'],
      )!,
      balanceAfterPesewas: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}balance_after_pesewas'],
      ),
      counterpartyName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counterparty_name'],
      ),
      counterpartyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counterparty_id'],
      ),
      reference: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reference'],
      ),
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurred_at'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      source: $TransactionsTable.$convertersource.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}source'],
        )!,
      ),
      drawFromCashPool: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}draw_from_cash_pool'],
      )!,
      userEdited: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}user_edited'],
      )!,
      editedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}edited_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $TransactionsTable createAlias(String alias) {
    return $TransactionsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<TransactionType, String, String> $convertertype =
      const EnumNameConverter<TransactionType>(TransactionType.values);
  static JsonTypeConverter2<TransactionType?, String?, String?>
  $convertertypen = JsonTypeConverter2.asNullable($convertertype);
  static JsonTypeConverter2<Direction, String, String> $converterdirection =
      const EnumNameConverter<Direction>(Direction.values);
  static JsonTypeConverter2<TxnSource, String, String> $convertersource =
      const EnumNameConverter<TxnSource>(TxnSource.values);
}

class Transaction extends DataClass implements Insertable<Transaction> {
  final String id;
  final String provider;
  final String? providerTxnId;
  final String dedupKey;
  final TransactionType? type;
  final Direction direction;
  final int amountPesewas;
  final int feePesewas;
  final int taxPesewas;
  final int? balanceAfterPesewas;
  final String? counterpartyName;
  final String? counterpartyId;
  final String? reference;
  final int occurredAt;
  final String categoryId;
  final String? note;
  final TxnSource source;
  final bool drawFromCashPool;
  final bool userEdited;
  final int? editedAt;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  const Transaction({
    required this.id,
    required this.provider,
    this.providerTxnId,
    required this.dedupKey,
    this.type,
    required this.direction,
    required this.amountPesewas,
    required this.feePesewas,
    required this.taxPesewas,
    this.balanceAfterPesewas,
    this.counterpartyName,
    this.counterpartyId,
    this.reference,
    required this.occurredAt,
    required this.categoryId,
    this.note,
    required this.source,
    required this.drawFromCashPool,
    required this.userEdited,
    this.editedAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['provider'] = Variable<String>(provider);
    if (!nullToAbsent || providerTxnId != null) {
      map['provider_txn_id'] = Variable<String>(providerTxnId);
    }
    map['dedup_key'] = Variable<String>(dedupKey);
    if (!nullToAbsent || type != null) {
      map['type'] = Variable<String>(
        $TransactionsTable.$convertertypen.toSql(type),
      );
    }
    {
      map['direction'] = Variable<String>(
        $TransactionsTable.$converterdirection.toSql(direction),
      );
    }
    map['amount_pesewas'] = Variable<int>(amountPesewas);
    map['fee_pesewas'] = Variable<int>(feePesewas);
    map['tax_pesewas'] = Variable<int>(taxPesewas);
    if (!nullToAbsent || balanceAfterPesewas != null) {
      map['balance_after_pesewas'] = Variable<int>(balanceAfterPesewas);
    }
    if (!nullToAbsent || counterpartyName != null) {
      map['counterparty_name'] = Variable<String>(counterpartyName);
    }
    if (!nullToAbsent || counterpartyId != null) {
      map['counterparty_id'] = Variable<String>(counterpartyId);
    }
    if (!nullToAbsent || reference != null) {
      map['reference'] = Variable<String>(reference);
    }
    map['occurred_at'] = Variable<int>(occurredAt);
    map['category_id'] = Variable<String>(categoryId);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    {
      map['source'] = Variable<String>(
        $TransactionsTable.$convertersource.toSql(source),
      );
    }
    map['draw_from_cash_pool'] = Variable<bool>(drawFromCashPool);
    map['user_edited'] = Variable<bool>(userEdited);
    if (!nullToAbsent || editedAt != null) {
      map['edited_at'] = Variable<int>(editedAt);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  TransactionsCompanion toCompanion(bool nullToAbsent) {
    return TransactionsCompanion(
      id: Value(id),
      provider: Value(provider),
      providerTxnId: providerTxnId == null && nullToAbsent
          ? const Value.absent()
          : Value(providerTxnId),
      dedupKey: Value(dedupKey),
      type: type == null && nullToAbsent ? const Value.absent() : Value(type),
      direction: Value(direction),
      amountPesewas: Value(amountPesewas),
      feePesewas: Value(feePesewas),
      taxPesewas: Value(taxPesewas),
      balanceAfterPesewas: balanceAfterPesewas == null && nullToAbsent
          ? const Value.absent()
          : Value(balanceAfterPesewas),
      counterpartyName: counterpartyName == null && nullToAbsent
          ? const Value.absent()
          : Value(counterpartyName),
      counterpartyId: counterpartyId == null && nullToAbsent
          ? const Value.absent()
          : Value(counterpartyId),
      reference: reference == null && nullToAbsent
          ? const Value.absent()
          : Value(reference),
      occurredAt: Value(occurredAt),
      categoryId: Value(categoryId),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      source: Value(source),
      drawFromCashPool: Value(drawFromCashPool),
      userEdited: Value(userEdited),
      editedAt: editedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(editedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Transaction.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Transaction(
      id: serializer.fromJson<String>(json['id']),
      provider: serializer.fromJson<String>(json['provider']),
      providerTxnId: serializer.fromJson<String?>(json['providerTxnId']),
      dedupKey: serializer.fromJson<String>(json['dedupKey']),
      type: $TransactionsTable.$convertertypen.fromJson(
        serializer.fromJson<String?>(json['type']),
      ),
      direction: $TransactionsTable.$converterdirection.fromJson(
        serializer.fromJson<String>(json['direction']),
      ),
      amountPesewas: serializer.fromJson<int>(json['amountPesewas']),
      feePesewas: serializer.fromJson<int>(json['feePesewas']),
      taxPesewas: serializer.fromJson<int>(json['taxPesewas']),
      balanceAfterPesewas: serializer.fromJson<int?>(
        json['balanceAfterPesewas'],
      ),
      counterpartyName: serializer.fromJson<String?>(json['counterpartyName']),
      counterpartyId: serializer.fromJson<String?>(json['counterpartyId']),
      reference: serializer.fromJson<String?>(json['reference']),
      occurredAt: serializer.fromJson<int>(json['occurredAt']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      note: serializer.fromJson<String?>(json['note']),
      source: $TransactionsTable.$convertersource.fromJson(
        serializer.fromJson<String>(json['source']),
      ),
      drawFromCashPool: serializer.fromJson<bool>(json['drawFromCashPool']),
      userEdited: serializer.fromJson<bool>(json['userEdited']),
      editedAt: serializer.fromJson<int?>(json['editedAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'provider': serializer.toJson<String>(provider),
      'providerTxnId': serializer.toJson<String?>(providerTxnId),
      'dedupKey': serializer.toJson<String>(dedupKey),
      'type': serializer.toJson<String?>(
        $TransactionsTable.$convertertypen.toJson(type),
      ),
      'direction': serializer.toJson<String>(
        $TransactionsTable.$converterdirection.toJson(direction),
      ),
      'amountPesewas': serializer.toJson<int>(amountPesewas),
      'feePesewas': serializer.toJson<int>(feePesewas),
      'taxPesewas': serializer.toJson<int>(taxPesewas),
      'balanceAfterPesewas': serializer.toJson<int?>(balanceAfterPesewas),
      'counterpartyName': serializer.toJson<String?>(counterpartyName),
      'counterpartyId': serializer.toJson<String?>(counterpartyId),
      'reference': serializer.toJson<String?>(reference),
      'occurredAt': serializer.toJson<int>(occurredAt),
      'categoryId': serializer.toJson<String>(categoryId),
      'note': serializer.toJson<String?>(note),
      'source': serializer.toJson<String>(
        $TransactionsTable.$convertersource.toJson(source),
      ),
      'drawFromCashPool': serializer.toJson<bool>(drawFromCashPool),
      'userEdited': serializer.toJson<bool>(userEdited),
      'editedAt': serializer.toJson<int?>(editedAt),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Transaction copyWith({
    String? id,
    String? provider,
    Value<String?> providerTxnId = const Value.absent(),
    String? dedupKey,
    Value<TransactionType?> type = const Value.absent(),
    Direction? direction,
    int? amountPesewas,
    int? feePesewas,
    int? taxPesewas,
    Value<int?> balanceAfterPesewas = const Value.absent(),
    Value<String?> counterpartyName = const Value.absent(),
    Value<String?> counterpartyId = const Value.absent(),
    Value<String?> reference = const Value.absent(),
    int? occurredAt,
    String? categoryId,
    Value<String?> note = const Value.absent(),
    TxnSource? source,
    bool? drawFromCashPool,
    bool? userEdited,
    Value<int?> editedAt = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => Transaction(
    id: id ?? this.id,
    provider: provider ?? this.provider,
    providerTxnId: providerTxnId.present
        ? providerTxnId.value
        : this.providerTxnId,
    dedupKey: dedupKey ?? this.dedupKey,
    type: type.present ? type.value : this.type,
    direction: direction ?? this.direction,
    amountPesewas: amountPesewas ?? this.amountPesewas,
    feePesewas: feePesewas ?? this.feePesewas,
    taxPesewas: taxPesewas ?? this.taxPesewas,
    balanceAfterPesewas: balanceAfterPesewas.present
        ? balanceAfterPesewas.value
        : this.balanceAfterPesewas,
    counterpartyName: counterpartyName.present
        ? counterpartyName.value
        : this.counterpartyName,
    counterpartyId: counterpartyId.present
        ? counterpartyId.value
        : this.counterpartyId,
    reference: reference.present ? reference.value : this.reference,
    occurredAt: occurredAt ?? this.occurredAt,
    categoryId: categoryId ?? this.categoryId,
    note: note.present ? note.value : this.note,
    source: source ?? this.source,
    drawFromCashPool: drawFromCashPool ?? this.drawFromCashPool,
    userEdited: userEdited ?? this.userEdited,
    editedAt: editedAt.present ? editedAt.value : this.editedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Transaction copyWithCompanion(TransactionsCompanion data) {
    return Transaction(
      id: data.id.present ? data.id.value : this.id,
      provider: data.provider.present ? data.provider.value : this.provider,
      providerTxnId: data.providerTxnId.present
          ? data.providerTxnId.value
          : this.providerTxnId,
      dedupKey: data.dedupKey.present ? data.dedupKey.value : this.dedupKey,
      type: data.type.present ? data.type.value : this.type,
      direction: data.direction.present ? data.direction.value : this.direction,
      amountPesewas: data.amountPesewas.present
          ? data.amountPesewas.value
          : this.amountPesewas,
      feePesewas: data.feePesewas.present
          ? data.feePesewas.value
          : this.feePesewas,
      taxPesewas: data.taxPesewas.present
          ? data.taxPesewas.value
          : this.taxPesewas,
      balanceAfterPesewas: data.balanceAfterPesewas.present
          ? data.balanceAfterPesewas.value
          : this.balanceAfterPesewas,
      counterpartyName: data.counterpartyName.present
          ? data.counterpartyName.value
          : this.counterpartyName,
      counterpartyId: data.counterpartyId.present
          ? data.counterpartyId.value
          : this.counterpartyId,
      reference: data.reference.present ? data.reference.value : this.reference,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      note: data.note.present ? data.note.value : this.note,
      source: data.source.present ? data.source.value : this.source,
      drawFromCashPool: data.drawFromCashPool.present
          ? data.drawFromCashPool.value
          : this.drawFromCashPool,
      userEdited: data.userEdited.present
          ? data.userEdited.value
          : this.userEdited,
      editedAt: data.editedAt.present ? data.editedAt.value : this.editedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Transaction(')
          ..write('id: $id, ')
          ..write('provider: $provider, ')
          ..write('providerTxnId: $providerTxnId, ')
          ..write('dedupKey: $dedupKey, ')
          ..write('type: $type, ')
          ..write('direction: $direction, ')
          ..write('amountPesewas: $amountPesewas, ')
          ..write('feePesewas: $feePesewas, ')
          ..write('taxPesewas: $taxPesewas, ')
          ..write('balanceAfterPesewas: $balanceAfterPesewas, ')
          ..write('counterpartyName: $counterpartyName, ')
          ..write('counterpartyId: $counterpartyId, ')
          ..write('reference: $reference, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('categoryId: $categoryId, ')
          ..write('note: $note, ')
          ..write('source: $source, ')
          ..write('drawFromCashPool: $drawFromCashPool, ')
          ..write('userEdited: $userEdited, ')
          ..write('editedAt: $editedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    provider,
    providerTxnId,
    dedupKey,
    type,
    direction,
    amountPesewas,
    feePesewas,
    taxPesewas,
    balanceAfterPesewas,
    counterpartyName,
    counterpartyId,
    reference,
    occurredAt,
    categoryId,
    note,
    source,
    drawFromCashPool,
    userEdited,
    editedAt,
    createdAt,
    updatedAt,
    deletedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Transaction &&
          other.id == this.id &&
          other.provider == this.provider &&
          other.providerTxnId == this.providerTxnId &&
          other.dedupKey == this.dedupKey &&
          other.type == this.type &&
          other.direction == this.direction &&
          other.amountPesewas == this.amountPesewas &&
          other.feePesewas == this.feePesewas &&
          other.taxPesewas == this.taxPesewas &&
          other.balanceAfterPesewas == this.balanceAfterPesewas &&
          other.counterpartyName == this.counterpartyName &&
          other.counterpartyId == this.counterpartyId &&
          other.reference == this.reference &&
          other.occurredAt == this.occurredAt &&
          other.categoryId == this.categoryId &&
          other.note == this.note &&
          other.source == this.source &&
          other.drawFromCashPool == this.drawFromCashPool &&
          other.userEdited == this.userEdited &&
          other.editedAt == this.editedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt);
}

class TransactionsCompanion extends UpdateCompanion<Transaction> {
  final Value<String> id;
  final Value<String> provider;
  final Value<String?> providerTxnId;
  final Value<String> dedupKey;
  final Value<TransactionType?> type;
  final Value<Direction> direction;
  final Value<int> amountPesewas;
  final Value<int> feePesewas;
  final Value<int> taxPesewas;
  final Value<int?> balanceAfterPesewas;
  final Value<String?> counterpartyName;
  final Value<String?> counterpartyId;
  final Value<String?> reference;
  final Value<int> occurredAt;
  final Value<String> categoryId;
  final Value<String?> note;
  final Value<TxnSource> source;
  final Value<bool> drawFromCashPool;
  final Value<bool> userEdited;
  final Value<int?> editedAt;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const TransactionsCompanion({
    this.id = const Value.absent(),
    this.provider = const Value.absent(),
    this.providerTxnId = const Value.absent(),
    this.dedupKey = const Value.absent(),
    this.type = const Value.absent(),
    this.direction = const Value.absent(),
    this.amountPesewas = const Value.absent(),
    this.feePesewas = const Value.absent(),
    this.taxPesewas = const Value.absent(),
    this.balanceAfterPesewas = const Value.absent(),
    this.counterpartyName = const Value.absent(),
    this.counterpartyId = const Value.absent(),
    this.reference = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.note = const Value.absent(),
    this.source = const Value.absent(),
    this.drawFromCashPool = const Value.absent(),
    this.userEdited = const Value.absent(),
    this.editedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionsCompanion.insert({
    required String id,
    required String provider,
    this.providerTxnId = const Value.absent(),
    required String dedupKey,
    this.type = const Value.absent(),
    required Direction direction,
    required int amountPesewas,
    this.feePesewas = const Value.absent(),
    this.taxPesewas = const Value.absent(),
    this.balanceAfterPesewas = const Value.absent(),
    this.counterpartyName = const Value.absent(),
    this.counterpartyId = const Value.absent(),
    this.reference = const Value.absent(),
    required int occurredAt,
    required String categoryId,
    this.note = const Value.absent(),
    required TxnSource source,
    this.drawFromCashPool = const Value.absent(),
    this.userEdited = const Value.absent(),
    this.editedAt = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       provider = Value(provider),
       dedupKey = Value(dedupKey),
       direction = Value(direction),
       amountPesewas = Value(amountPesewas),
       occurredAt = Value(occurredAt),
       categoryId = Value(categoryId),
       source = Value(source),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Transaction> custom({
    Expression<String>? id,
    Expression<String>? provider,
    Expression<String>? providerTxnId,
    Expression<String>? dedupKey,
    Expression<String>? type,
    Expression<String>? direction,
    Expression<int>? amountPesewas,
    Expression<int>? feePesewas,
    Expression<int>? taxPesewas,
    Expression<int>? balanceAfterPesewas,
    Expression<String>? counterpartyName,
    Expression<String>? counterpartyId,
    Expression<String>? reference,
    Expression<int>? occurredAt,
    Expression<String>? categoryId,
    Expression<String>? note,
    Expression<String>? source,
    Expression<bool>? drawFromCashPool,
    Expression<bool>? userEdited,
    Expression<int>? editedAt,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (provider != null) 'provider': provider,
      if (providerTxnId != null) 'provider_txn_id': providerTxnId,
      if (dedupKey != null) 'dedup_key': dedupKey,
      if (type != null) 'type': type,
      if (direction != null) 'direction': direction,
      if (amountPesewas != null) 'amount_pesewas': amountPesewas,
      if (feePesewas != null) 'fee_pesewas': feePesewas,
      if (taxPesewas != null) 'tax_pesewas': taxPesewas,
      if (balanceAfterPesewas != null)
        'balance_after_pesewas': balanceAfterPesewas,
      if (counterpartyName != null) 'counterparty_name': counterpartyName,
      if (counterpartyId != null) 'counterparty_id': counterpartyId,
      if (reference != null) 'reference': reference,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (categoryId != null) 'category_id': categoryId,
      if (note != null) 'note': note,
      if (source != null) 'source': source,
      if (drawFromCashPool != null) 'draw_from_cash_pool': drawFromCashPool,
      if (userEdited != null) 'user_edited': userEdited,
      if (editedAt != null) 'edited_at': editedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionsCompanion copyWith({
    Value<String>? id,
    Value<String>? provider,
    Value<String?>? providerTxnId,
    Value<String>? dedupKey,
    Value<TransactionType?>? type,
    Value<Direction>? direction,
    Value<int>? amountPesewas,
    Value<int>? feePesewas,
    Value<int>? taxPesewas,
    Value<int?>? balanceAfterPesewas,
    Value<String?>? counterpartyName,
    Value<String?>? counterpartyId,
    Value<String?>? reference,
    Value<int>? occurredAt,
    Value<String>? categoryId,
    Value<String?>? note,
    Value<TxnSource>? source,
    Value<bool>? drawFromCashPool,
    Value<bool>? userEdited,
    Value<int?>? editedAt,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return TransactionsCompanion(
      id: id ?? this.id,
      provider: provider ?? this.provider,
      providerTxnId: providerTxnId ?? this.providerTxnId,
      dedupKey: dedupKey ?? this.dedupKey,
      type: type ?? this.type,
      direction: direction ?? this.direction,
      amountPesewas: amountPesewas ?? this.amountPesewas,
      feePesewas: feePesewas ?? this.feePesewas,
      taxPesewas: taxPesewas ?? this.taxPesewas,
      balanceAfterPesewas: balanceAfterPesewas ?? this.balanceAfterPesewas,
      counterpartyName: counterpartyName ?? this.counterpartyName,
      counterpartyId: counterpartyId ?? this.counterpartyId,
      reference: reference ?? this.reference,
      occurredAt: occurredAt ?? this.occurredAt,
      categoryId: categoryId ?? this.categoryId,
      note: note ?? this.note,
      source: source ?? this.source,
      drawFromCashPool: drawFromCashPool ?? this.drawFromCashPool,
      userEdited: userEdited ?? this.userEdited,
      editedAt: editedAt ?? this.editedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (provider.present) {
      map['provider'] = Variable<String>(provider.value);
    }
    if (providerTxnId.present) {
      map['provider_txn_id'] = Variable<String>(providerTxnId.value);
    }
    if (dedupKey.present) {
      map['dedup_key'] = Variable<String>(dedupKey.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $TransactionsTable.$convertertypen.toSql(type.value),
      );
    }
    if (direction.present) {
      map['direction'] = Variable<String>(
        $TransactionsTable.$converterdirection.toSql(direction.value),
      );
    }
    if (amountPesewas.present) {
      map['amount_pesewas'] = Variable<int>(amountPesewas.value);
    }
    if (feePesewas.present) {
      map['fee_pesewas'] = Variable<int>(feePesewas.value);
    }
    if (taxPesewas.present) {
      map['tax_pesewas'] = Variable<int>(taxPesewas.value);
    }
    if (balanceAfterPesewas.present) {
      map['balance_after_pesewas'] = Variable<int>(balanceAfterPesewas.value);
    }
    if (counterpartyName.present) {
      map['counterparty_name'] = Variable<String>(counterpartyName.value);
    }
    if (counterpartyId.present) {
      map['counterparty_id'] = Variable<String>(counterpartyId.value);
    }
    if (reference.present) {
      map['reference'] = Variable<String>(reference.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<int>(occurredAt.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(
        $TransactionsTable.$convertersource.toSql(source.value),
      );
    }
    if (drawFromCashPool.present) {
      map['draw_from_cash_pool'] = Variable<bool>(drawFromCashPool.value);
    }
    if (userEdited.present) {
      map['user_edited'] = Variable<bool>(userEdited.value);
    }
    if (editedAt.present) {
      map['edited_at'] = Variable<int>(editedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsCompanion(')
          ..write('id: $id, ')
          ..write('provider: $provider, ')
          ..write('providerTxnId: $providerTxnId, ')
          ..write('dedupKey: $dedupKey, ')
          ..write('type: $type, ')
          ..write('direction: $direction, ')
          ..write('amountPesewas: $amountPesewas, ')
          ..write('feePesewas: $feePesewas, ')
          ..write('taxPesewas: $taxPesewas, ')
          ..write('balanceAfterPesewas: $balanceAfterPesewas, ')
          ..write('counterpartyName: $counterpartyName, ')
          ..write('counterpartyId: $counterpartyId, ')
          ..write('reference: $reference, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('categoryId: $categoryId, ')
          ..write('note: $note, ')
          ..write('source: $source, ')
          ..write('drawFromCashPool: $drawFromCashPool, ')
          ..write('userEdited: $userEdited, ')
          ..write('editedAt: $editedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTable extends Categories
    with TableInfo<$CategoriesTable, Category> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _slugMeta = const VerificationMeta('slug');
  @override
  late final GeneratedColumn<String> slug = GeneratedColumn<String>(
    'slug',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorHexMeta = const VerificationMeta(
    'colorHex',
  );
  @override
  late final GeneratedColumn<String> colorHex = GeneratedColumn<String>(
    'color_hex',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<CategoryKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<CategoryKind>($CategoriesTable.$converterkind);
  static const VerificationMeta _excludeFromTotalsMeta = const VerificationMeta(
    'excludeFromTotals',
  );
  @override
  late final GeneratedColumn<bool> excludeFromTotals = GeneratedColumn<bool>(
    'exclude_from_totals',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("exclude_from_totals" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isDefaultMeta = const VerificationMeta(
    'isDefault',
  );
  @override
  late final GeneratedColumn<bool> isDefault = GeneratedColumn<bool>(
    'is_default',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_default" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    slug,
    icon,
    colorHex,
    kind,
    excludeFromTotals,
    isDefault,
    sortOrder,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<Category> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('slug')) {
      context.handle(
        _slugMeta,
        slug.isAcceptableOrUnknown(data['slug']!, _slugMeta),
      );
    } else if (isInserting) {
      context.missing(_slugMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    } else if (isInserting) {
      context.missing(_iconMeta);
    }
    if (data.containsKey('color_hex')) {
      context.handle(
        _colorHexMeta,
        colorHex.isAcceptableOrUnknown(data['color_hex']!, _colorHexMeta),
      );
    } else if (isInserting) {
      context.missing(_colorHexMeta);
    }
    if (data.containsKey('exclude_from_totals')) {
      context.handle(
        _excludeFromTotalsMeta,
        excludeFromTotals.isAcceptableOrUnknown(
          data['exclude_from_totals']!,
          _excludeFromTotalsMeta,
        ),
      );
    }
    if (data.containsKey('is_default')) {
      context.handle(
        _isDefaultMeta,
        isDefault.isAcceptableOrUnknown(data['is_default']!, _isDefaultMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Category map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Category(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      slug: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}slug'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      )!,
      colorHex: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_hex'],
      )!,
      kind: $CategoriesTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      excludeFromTotals: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}exclude_from_totals'],
      )!,
      isDefault: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_default'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $CategoriesTable createAlias(String alias) {
    return $CategoriesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<CategoryKind, String, String> $converterkind =
      const EnumNameConverter<CategoryKind>(CategoryKind.values);
}

class Category extends DataClass implements Insertable<Category> {
  final String id;
  final String name;
  final String slug;
  final String icon;
  final String colorHex;
  final CategoryKind kind;
  final bool excludeFromTotals;
  final bool isDefault;
  final int sortOrder;
  final int? deletedAt;
  const Category({
    required this.id,
    required this.name,
    required this.slug,
    required this.icon,
    required this.colorHex,
    required this.kind,
    required this.excludeFromTotals,
    required this.isDefault,
    required this.sortOrder,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['slug'] = Variable<String>(slug);
    map['icon'] = Variable<String>(icon);
    map['color_hex'] = Variable<String>(colorHex);
    {
      map['kind'] = Variable<String>(
        $CategoriesTable.$converterkind.toSql(kind),
      );
    }
    map['exclude_from_totals'] = Variable<bool>(excludeFromTotals);
    map['is_default'] = Variable<bool>(isDefault);
    map['sort_order'] = Variable<int>(sortOrder);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      id: Value(id),
      name: Value(name),
      slug: Value(slug),
      icon: Value(icon),
      colorHex: Value(colorHex),
      kind: Value(kind),
      excludeFromTotals: Value(excludeFromTotals),
      isDefault: Value(isDefault),
      sortOrder: Value(sortOrder),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Category.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Category(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      slug: serializer.fromJson<String>(json['slug']),
      icon: serializer.fromJson<String>(json['icon']),
      colorHex: serializer.fromJson<String>(json['colorHex']),
      kind: $CategoriesTable.$converterkind.fromJson(
        serializer.fromJson<String>(json['kind']),
      ),
      excludeFromTotals: serializer.fromJson<bool>(json['excludeFromTotals']),
      isDefault: serializer.fromJson<bool>(json['isDefault']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'slug': serializer.toJson<String>(slug),
      'icon': serializer.toJson<String>(icon),
      'colorHex': serializer.toJson<String>(colorHex),
      'kind': serializer.toJson<String>(
        $CategoriesTable.$converterkind.toJson(kind),
      ),
      'excludeFromTotals': serializer.toJson<bool>(excludeFromTotals),
      'isDefault': serializer.toJson<bool>(isDefault),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Category copyWith({
    String? id,
    String? name,
    String? slug,
    String? icon,
    String? colorHex,
    CategoryKind? kind,
    bool? excludeFromTotals,
    bool? isDefault,
    int? sortOrder,
    Value<int?> deletedAt = const Value.absent(),
  }) => Category(
    id: id ?? this.id,
    name: name ?? this.name,
    slug: slug ?? this.slug,
    icon: icon ?? this.icon,
    colorHex: colorHex ?? this.colorHex,
    kind: kind ?? this.kind,
    excludeFromTotals: excludeFromTotals ?? this.excludeFromTotals,
    isDefault: isDefault ?? this.isDefault,
    sortOrder: sortOrder ?? this.sortOrder,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Category copyWithCompanion(CategoriesCompanion data) {
    return Category(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      slug: data.slug.present ? data.slug.value : this.slug,
      icon: data.icon.present ? data.icon.value : this.icon,
      colorHex: data.colorHex.present ? data.colorHex.value : this.colorHex,
      kind: data.kind.present ? data.kind.value : this.kind,
      excludeFromTotals: data.excludeFromTotals.present
          ? data.excludeFromTotals.value
          : this.excludeFromTotals,
      isDefault: data.isDefault.present ? data.isDefault.value : this.isDefault,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Category(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('slug: $slug, ')
          ..write('icon: $icon, ')
          ..write('colorHex: $colorHex, ')
          ..write('kind: $kind, ')
          ..write('excludeFromTotals: $excludeFromTotals, ')
          ..write('isDefault: $isDefault, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    slug,
    icon,
    colorHex,
    kind,
    excludeFromTotals,
    isDefault,
    sortOrder,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Category &&
          other.id == this.id &&
          other.name == this.name &&
          other.slug == this.slug &&
          other.icon == this.icon &&
          other.colorHex == this.colorHex &&
          other.kind == this.kind &&
          other.excludeFromTotals == this.excludeFromTotals &&
          other.isDefault == this.isDefault &&
          other.sortOrder == this.sortOrder &&
          other.deletedAt == this.deletedAt);
}

class CategoriesCompanion extends UpdateCompanion<Category> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> slug;
  final Value<String> icon;
  final Value<String> colorHex;
  final Value<CategoryKind> kind;
  final Value<bool> excludeFromTotals;
  final Value<bool> isDefault;
  final Value<int> sortOrder;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const CategoriesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.slug = const Value.absent(),
    this.icon = const Value.absent(),
    this.colorHex = const Value.absent(),
    this.kind = const Value.absent(),
    this.excludeFromTotals = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoriesCompanion.insert({
    required String id,
    required String name,
    required String slug,
    required String icon,
    required String colorHex,
    required CategoryKind kind,
    this.excludeFromTotals = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       slug = Value(slug),
       icon = Value(icon),
       colorHex = Value(colorHex),
       kind = Value(kind);
  static Insertable<Category> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? slug,
    Expression<String>? icon,
    Expression<String>? colorHex,
    Expression<String>? kind,
    Expression<bool>? excludeFromTotals,
    Expression<bool>? isDefault,
    Expression<int>? sortOrder,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (slug != null) 'slug': slug,
      if (icon != null) 'icon': icon,
      if (colorHex != null) 'color_hex': colorHex,
      if (kind != null) 'kind': kind,
      if (excludeFromTotals != null) 'exclude_from_totals': excludeFromTotals,
      if (isDefault != null) 'is_default': isDefault,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoriesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? slug,
    Value<String>? icon,
    Value<String>? colorHex,
    Value<CategoryKind>? kind,
    Value<bool>? excludeFromTotals,
    Value<bool>? isDefault,
    Value<int>? sortOrder,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return CategoriesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      slug: slug ?? this.slug,
      icon: icon ?? this.icon,
      colorHex: colorHex ?? this.colorHex,
      kind: kind ?? this.kind,
      excludeFromTotals: excludeFromTotals ?? this.excludeFromTotals,
      isDefault: isDefault ?? this.isDefault,
      sortOrder: sortOrder ?? this.sortOrder,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (slug.present) {
      map['slug'] = Variable<String>(slug.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (colorHex.present) {
      map['color_hex'] = Variable<String>(colorHex.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $CategoriesTable.$converterkind.toSql(kind.value),
      );
    }
    if (excludeFromTotals.present) {
      map['exclude_from_totals'] = Variable<bool>(excludeFromTotals.value);
    }
    if (isDefault.present) {
      map['is_default'] = Variable<bool>(isDefault.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('slug: $slug, ')
          ..write('icon: $icon, ')
          ..write('colorHex: $colorHex, ')
          ..write('kind: $kind, ')
          ..write('excludeFromTotals: $excludeFromTotals, ')
          ..write('isDefault: $isDefault, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoryRulesTable extends CategoryRules
    with TableInfo<$CategoryRulesTable, CategoryRule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoryRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MatchField, String> matchField =
      GeneratedColumn<String>(
        'match_field',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MatchField>($CategoryRulesTable.$convertermatchField);
  static const VerificationMeta _matchValueMeta = const VerificationMeta(
    'matchValue',
  );
  @override
  late final GeneratedColumn<String> matchValue = GeneratedColumn<String>(
    'match_value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    matchField,
    matchValue,
    categoryId,
    createdAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'category_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryRule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('match_value')) {
      context.handle(
        _matchValueMeta,
        matchValue.isAcceptableOrUnknown(data['match_value']!, _matchValueMeta),
      );
    } else if (isInserting) {
      context.missing(_matchValueMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoryRule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryRule(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      matchField: $CategoryRulesTable.$convertermatchField.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}match_field'],
        )!,
      ),
      matchValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}match_value'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $CategoryRulesTable createAlias(String alias) {
    return $CategoryRulesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<MatchField, String, String> $convertermatchField =
      const EnumNameConverter<MatchField>(MatchField.values);
}

class CategoryRule extends DataClass implements Insertable<CategoryRule> {
  final String id;
  final MatchField matchField;
  final String matchValue;
  final String categoryId;
  final int createdAt;
  final int? deletedAt;
  const CategoryRule({
    required this.id,
    required this.matchField,
    required this.matchValue,
    required this.categoryId,
    required this.createdAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    {
      map['match_field'] = Variable<String>(
        $CategoryRulesTable.$convertermatchField.toSql(matchField),
      );
    }
    map['match_value'] = Variable<String>(matchValue);
    map['category_id'] = Variable<String>(categoryId);
    map['created_at'] = Variable<int>(createdAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  CategoryRulesCompanion toCompanion(bool nullToAbsent) {
    return CategoryRulesCompanion(
      id: Value(id),
      matchField: Value(matchField),
      matchValue: Value(matchValue),
      categoryId: Value(categoryId),
      createdAt: Value(createdAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory CategoryRule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryRule(
      id: serializer.fromJson<String>(json['id']),
      matchField: $CategoryRulesTable.$convertermatchField.fromJson(
        serializer.fromJson<String>(json['matchField']),
      ),
      matchValue: serializer.fromJson<String>(json['matchValue']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'matchField': serializer.toJson<String>(
        $CategoryRulesTable.$convertermatchField.toJson(matchField),
      ),
      'matchValue': serializer.toJson<String>(matchValue),
      'categoryId': serializer.toJson<String>(categoryId),
      'createdAt': serializer.toJson<int>(createdAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  CategoryRule copyWith({
    String? id,
    MatchField? matchField,
    String? matchValue,
    String? categoryId,
    int? createdAt,
    Value<int?> deletedAt = const Value.absent(),
  }) => CategoryRule(
    id: id ?? this.id,
    matchField: matchField ?? this.matchField,
    matchValue: matchValue ?? this.matchValue,
    categoryId: categoryId ?? this.categoryId,
    createdAt: createdAt ?? this.createdAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  CategoryRule copyWithCompanion(CategoryRulesCompanion data) {
    return CategoryRule(
      id: data.id.present ? data.id.value : this.id,
      matchField: data.matchField.present
          ? data.matchField.value
          : this.matchField,
      matchValue: data.matchValue.present
          ? data.matchValue.value
          : this.matchValue,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryRule(')
          ..write('id: $id, ')
          ..write('matchField: $matchField, ')
          ..write('matchValue: $matchValue, ')
          ..write('categoryId: $categoryId, ')
          ..write('createdAt: $createdAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, matchField, matchValue, categoryId, createdAt, deletedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryRule &&
          other.id == this.id &&
          other.matchField == this.matchField &&
          other.matchValue == this.matchValue &&
          other.categoryId == this.categoryId &&
          other.createdAt == this.createdAt &&
          other.deletedAt == this.deletedAt);
}

class CategoryRulesCompanion extends UpdateCompanion<CategoryRule> {
  final Value<String> id;
  final Value<MatchField> matchField;
  final Value<String> matchValue;
  final Value<String> categoryId;
  final Value<int> createdAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const CategoryRulesCompanion({
    this.id = const Value.absent(),
    this.matchField = const Value.absent(),
    this.matchValue = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoryRulesCompanion.insert({
    required String id,
    required MatchField matchField,
    required String matchValue,
    required String categoryId,
    required int createdAt,
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       matchField = Value(matchField),
       matchValue = Value(matchValue),
       categoryId = Value(categoryId),
       createdAt = Value(createdAt);
  static Insertable<CategoryRule> custom({
    Expression<String>? id,
    Expression<String>? matchField,
    Expression<String>? matchValue,
    Expression<String>? categoryId,
    Expression<int>? createdAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (matchField != null) 'match_field': matchField,
      if (matchValue != null) 'match_value': matchValue,
      if (categoryId != null) 'category_id': categoryId,
      if (createdAt != null) 'created_at': createdAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoryRulesCompanion copyWith({
    Value<String>? id,
    Value<MatchField>? matchField,
    Value<String>? matchValue,
    Value<String>? categoryId,
    Value<int>? createdAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return CategoryRulesCompanion(
      id: id ?? this.id,
      matchField: matchField ?? this.matchField,
      matchValue: matchValue ?? this.matchValue,
      categoryId: categoryId ?? this.categoryId,
      createdAt: createdAt ?? this.createdAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (matchField.present) {
      map['match_field'] = Variable<String>(
        $CategoryRulesTable.$convertermatchField.toSql(matchField.value),
      );
    }
    if (matchValue.present) {
      map['match_value'] = Variable<String>(matchValue.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoryRulesCompanion(')
          ..write('id: $id, ')
          ..write('matchField: $matchField, ')
          ..write('matchValue: $matchValue, ')
          ..write('categoryId: $categoryId, ')
          ..write('createdAt: $createdAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BudgetPlanTable extends BudgetPlan
    with TableInfo<$BudgetPlanTable, BudgetPlanData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BudgetPlanTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cycleStartDayMeta = const VerificationMeta(
    'cycleStartDay',
  );
  @override
  late final GeneratedColumn<int> cycleStartDay = GeneratedColumn<int>(
    'cycle_start_day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _budgetPesewasMeta = const VerificationMeta(
    'budgetPesewas',
  );
  @override
  late final GeneratedColumn<int> budgetPesewas = GeneratedColumn<int>(
    'budget_pesewas',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, cycleStartDay, budgetPesewas];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'budget_plan';
  @override
  VerificationContext validateIntegrity(
    Insertable<BudgetPlanData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('cycle_start_day')) {
      context.handle(
        _cycleStartDayMeta,
        cycleStartDay.isAcceptableOrUnknown(
          data['cycle_start_day']!,
          _cycleStartDayMeta,
        ),
      );
    }
    if (data.containsKey('budget_pesewas')) {
      context.handle(
        _budgetPesewasMeta,
        budgetPesewas.isAcceptableOrUnknown(
          data['budget_pesewas']!,
          _budgetPesewasMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BudgetPlanData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BudgetPlanData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      cycleStartDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cycle_start_day'],
      )!,
      budgetPesewas: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}budget_pesewas'],
      ),
    );
  }

  @override
  $BudgetPlanTable createAlias(String alias) {
    return $BudgetPlanTable(attachedDatabase, alias);
  }
}

class BudgetPlanData extends DataClass implements Insertable<BudgetPlanData> {
  final int id;
  final int cycleStartDay;
  final int? budgetPesewas;
  const BudgetPlanData({
    required this.id,
    required this.cycleStartDay,
    this.budgetPesewas,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['cycle_start_day'] = Variable<int>(cycleStartDay);
    if (!nullToAbsent || budgetPesewas != null) {
      map['budget_pesewas'] = Variable<int>(budgetPesewas);
    }
    return map;
  }

  BudgetPlanCompanion toCompanion(bool nullToAbsent) {
    return BudgetPlanCompanion(
      id: Value(id),
      cycleStartDay: Value(cycleStartDay),
      budgetPesewas: budgetPesewas == null && nullToAbsent
          ? const Value.absent()
          : Value(budgetPesewas),
    );
  }

  factory BudgetPlanData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BudgetPlanData(
      id: serializer.fromJson<int>(json['id']),
      cycleStartDay: serializer.fromJson<int>(json['cycleStartDay']),
      budgetPesewas: serializer.fromJson<int?>(json['budgetPesewas']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'cycleStartDay': serializer.toJson<int>(cycleStartDay),
      'budgetPesewas': serializer.toJson<int?>(budgetPesewas),
    };
  }

  BudgetPlanData copyWith({
    int? id,
    int? cycleStartDay,
    Value<int?> budgetPesewas = const Value.absent(),
  }) => BudgetPlanData(
    id: id ?? this.id,
    cycleStartDay: cycleStartDay ?? this.cycleStartDay,
    budgetPesewas: budgetPesewas.present
        ? budgetPesewas.value
        : this.budgetPesewas,
  );
  BudgetPlanData copyWithCompanion(BudgetPlanCompanion data) {
    return BudgetPlanData(
      id: data.id.present ? data.id.value : this.id,
      cycleStartDay: data.cycleStartDay.present
          ? data.cycleStartDay.value
          : this.cycleStartDay,
      budgetPesewas: data.budgetPesewas.present
          ? data.budgetPesewas.value
          : this.budgetPesewas,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BudgetPlanData(')
          ..write('id: $id, ')
          ..write('cycleStartDay: $cycleStartDay, ')
          ..write('budgetPesewas: $budgetPesewas')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, cycleStartDay, budgetPesewas);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BudgetPlanData &&
          other.id == this.id &&
          other.cycleStartDay == this.cycleStartDay &&
          other.budgetPesewas == this.budgetPesewas);
}

class BudgetPlanCompanion extends UpdateCompanion<BudgetPlanData> {
  final Value<int> id;
  final Value<int> cycleStartDay;
  final Value<int?> budgetPesewas;
  const BudgetPlanCompanion({
    this.id = const Value.absent(),
    this.cycleStartDay = const Value.absent(),
    this.budgetPesewas = const Value.absent(),
  });
  BudgetPlanCompanion.insert({
    this.id = const Value.absent(),
    this.cycleStartDay = const Value.absent(),
    this.budgetPesewas = const Value.absent(),
  });
  static Insertable<BudgetPlanData> custom({
    Expression<int>? id,
    Expression<int>? cycleStartDay,
    Expression<int>? budgetPesewas,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (cycleStartDay != null) 'cycle_start_day': cycleStartDay,
      if (budgetPesewas != null) 'budget_pesewas': budgetPesewas,
    });
  }

  BudgetPlanCompanion copyWith({
    Value<int>? id,
    Value<int>? cycleStartDay,
    Value<int?>? budgetPesewas,
  }) {
    return BudgetPlanCompanion(
      id: id ?? this.id,
      cycleStartDay: cycleStartDay ?? this.cycleStartDay,
      budgetPesewas: budgetPesewas ?? this.budgetPesewas,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (cycleStartDay.present) {
      map['cycle_start_day'] = Variable<int>(cycleStartDay.value);
    }
    if (budgetPesewas.present) {
      map['budget_pesewas'] = Variable<int>(budgetPesewas.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BudgetPlanCompanion(')
          ..write('id: $id, ')
          ..write('cycleStartDay: $cycleStartDay, ')
          ..write('budgetPesewas: $budgetPesewas')
          ..write(')'))
        .toString();
  }
}

class $AppStateTable extends AppState
    with TableInfo<$AppStateTable, AppStateData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _onboardingDoneMeta = const VerificationMeta(
    'onboardingDone',
  );
  @override
  late final GeneratedColumn<bool> onboardingDone = GeneratedColumn<bool>(
    'onboarding_done',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("onboarding_done" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumnWithTypeConverter<SmsPermissionState, String>
  smsPermissionState =
      GeneratedColumn<String>(
        'sms_permission_state',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('notAsked'),
      ).withConverter<SmsPermissionState>(
        $AppStateTable.$convertersmsPermissionState,
      );
  static const VerificationMeta _lastInboxScanAtMeta = const VerificationMeta(
    'lastInboxScanAt',
  );
  @override
  late final GeneratedColumn<int> lastInboxScanAt = GeneratedColumn<int>(
    'last_inbox_scan_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _themeModeMeta = const VerificationMeta(
    'themeMode',
  );
  @override
  late final GeneratedColumn<String> themeMode = GeneratedColumn<String>(
    'theme_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('system'),
  );
  static const VerificationMeta _balanceBlurMeta = const VerificationMeta(
    'balanceBlur',
  );
  @override
  late final GeneratedColumn<bool> balanceBlur = GeneratedColumn<bool>(
    'balance_blur',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("balance_blur" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _appLockEnabledMeta = const VerificationMeta(
    'appLockEnabled',
  );
  @override
  late final GeneratedColumn<bool> appLockEnabled = GeneratedColumn<bool>(
    'app_lock_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("app_lock_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _notificationPermissionAskedMeta =
      const VerificationMeta('notificationPermissionAsked');
  @override
  late final GeneratedColumn<bool> notificationPermissionAsked =
      GeneratedColumn<bool>(
        'notification_permission_asked',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("notification_permission_asked" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _notificationSortUsedMeta =
      const VerificationMeta('notificationSortUsed');
  @override
  late final GeneratedColumn<bool> notificationSortUsed = GeneratedColumn<bool>(
    'notification_sort_used',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("notification_sort_used" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _showWallyMeta = const VerificationMeta(
    'showWally',
  );
  @override
  late final GeneratedColumn<bool> showWally = GeneratedColumn<bool>(
    'show_wally',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_wally" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _hideTopAmountMeta = const VerificationMeta(
    'hideTopAmount',
  );
  @override
  late final GeneratedColumn<bool> hideTopAmount = GeneratedColumn<bool>(
    'hide_top_amount',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("hide_top_amount" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _guidesSeenMeta = const VerificationMeta(
    'guidesSeen',
  );
  @override
  late final GeneratedColumn<String> guidesSeen = GeneratedColumn<String>(
    'guides_seen',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _dailyReminderEnabledMeta =
      const VerificationMeta('dailyReminderEnabled');
  @override
  late final GeneratedColumn<bool> dailyReminderEnabled = GeneratedColumn<bool>(
    'daily_reminder_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("daily_reminder_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dailyReminderMinuteMeta =
      const VerificationMeta('dailyReminderMinute');
  @override
  late final GeneratedColumn<int> dailyReminderMinute = GeneratedColumn<int>(
    'daily_reminder_minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1200),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    onboardingDone,
    smsPermissionState,
    lastInboxScanAt,
    themeMode,
    balanceBlur,
    appLockEnabled,
    notificationPermissionAsked,
    notificationSortUsed,
    showWally,
    hideTopAmount,
    guidesSeen,
    dailyReminderEnabled,
    dailyReminderMinute,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppStateData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('onboarding_done')) {
      context.handle(
        _onboardingDoneMeta,
        onboardingDone.isAcceptableOrUnknown(
          data['onboarding_done']!,
          _onboardingDoneMeta,
        ),
      );
    }
    if (data.containsKey('last_inbox_scan_at')) {
      context.handle(
        _lastInboxScanAtMeta,
        lastInboxScanAt.isAcceptableOrUnknown(
          data['last_inbox_scan_at']!,
          _lastInboxScanAtMeta,
        ),
      );
    }
    if (data.containsKey('theme_mode')) {
      context.handle(
        _themeModeMeta,
        themeMode.isAcceptableOrUnknown(data['theme_mode']!, _themeModeMeta),
      );
    }
    if (data.containsKey('balance_blur')) {
      context.handle(
        _balanceBlurMeta,
        balanceBlur.isAcceptableOrUnknown(
          data['balance_blur']!,
          _balanceBlurMeta,
        ),
      );
    }
    if (data.containsKey('app_lock_enabled')) {
      context.handle(
        _appLockEnabledMeta,
        appLockEnabled.isAcceptableOrUnknown(
          data['app_lock_enabled']!,
          _appLockEnabledMeta,
        ),
      );
    }
    if (data.containsKey('notification_permission_asked')) {
      context.handle(
        _notificationPermissionAskedMeta,
        notificationPermissionAsked.isAcceptableOrUnknown(
          data['notification_permission_asked']!,
          _notificationPermissionAskedMeta,
        ),
      );
    }
    if (data.containsKey('notification_sort_used')) {
      context.handle(
        _notificationSortUsedMeta,
        notificationSortUsed.isAcceptableOrUnknown(
          data['notification_sort_used']!,
          _notificationSortUsedMeta,
        ),
      );
    }
    if (data.containsKey('show_wally')) {
      context.handle(
        _showWallyMeta,
        showWally.isAcceptableOrUnknown(data['show_wally']!, _showWallyMeta),
      );
    }
    if (data.containsKey('hide_top_amount')) {
      context.handle(
        _hideTopAmountMeta,
        hideTopAmount.isAcceptableOrUnknown(
          data['hide_top_amount']!,
          _hideTopAmountMeta,
        ),
      );
    }
    if (data.containsKey('guides_seen')) {
      context.handle(
        _guidesSeenMeta,
        guidesSeen.isAcceptableOrUnknown(data['guides_seen']!, _guidesSeenMeta),
      );
    }
    if (data.containsKey('daily_reminder_enabled')) {
      context.handle(
        _dailyReminderEnabledMeta,
        dailyReminderEnabled.isAcceptableOrUnknown(
          data['daily_reminder_enabled']!,
          _dailyReminderEnabledMeta,
        ),
      );
    }
    if (data.containsKey('daily_reminder_minute')) {
      context.handle(
        _dailyReminderMinuteMeta,
        dailyReminderMinute.isAcceptableOrUnknown(
          data['daily_reminder_minute']!,
          _dailyReminderMinuteMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AppStateData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppStateData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      onboardingDone: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}onboarding_done'],
      )!,
      smsPermissionState: $AppStateTable.$convertersmsPermissionState.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}sms_permission_state'],
        )!,
      ),
      lastInboxScanAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_inbox_scan_at'],
      ),
      themeMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}theme_mode'],
      )!,
      balanceBlur: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}balance_blur'],
      )!,
      appLockEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}app_lock_enabled'],
      )!,
      notificationPermissionAsked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}notification_permission_asked'],
      )!,
      notificationSortUsed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}notification_sort_used'],
      )!,
      showWally: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_wally'],
      )!,
      hideTopAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}hide_top_amount'],
      )!,
      guidesSeen: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}guides_seen'],
      )!,
      dailyReminderEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}daily_reminder_enabled'],
      )!,
      dailyReminderMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}daily_reminder_minute'],
      )!,
    );
  }

  @override
  $AppStateTable createAlias(String alias) {
    return $AppStateTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<SmsPermissionState, String, String>
  $convertersmsPermissionState = const EnumNameConverter<SmsPermissionState>(
    SmsPermissionState.values,
  );
}

class AppStateData extends DataClass implements Insertable<AppStateData> {
  final int id;
  final bool onboardingDone;
  final SmsPermissionState smsPermissionState;
  final int? lastInboxScanAt;
  final String themeMode;

  /// Hides every amount in the app (Settings).
  final bool balanceBlur;
  final bool appLockEnabled;
  final bool notificationPermissionAsked;
  final bool notificationSortUsed;
  final bool showWally;

  /// Hides only the figure at the top of Today (its eye button).
  final bool hideTopAmount;

  /// Comma-separated `WallyGuide` names the user has dismissed.
  final String guidesSeen;
  final bool dailyReminderEnabled;

  /// Minutes after midnight in Accra. 1200 is 20:00.
  final int dailyReminderMinute;
  const AppStateData({
    required this.id,
    required this.onboardingDone,
    required this.smsPermissionState,
    this.lastInboxScanAt,
    required this.themeMode,
    required this.balanceBlur,
    required this.appLockEnabled,
    required this.notificationPermissionAsked,
    required this.notificationSortUsed,
    required this.showWally,
    required this.hideTopAmount,
    required this.guidesSeen,
    required this.dailyReminderEnabled,
    required this.dailyReminderMinute,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['onboarding_done'] = Variable<bool>(onboardingDone);
    {
      map['sms_permission_state'] = Variable<String>(
        $AppStateTable.$convertersmsPermissionState.toSql(smsPermissionState),
      );
    }
    if (!nullToAbsent || lastInboxScanAt != null) {
      map['last_inbox_scan_at'] = Variable<int>(lastInboxScanAt);
    }
    map['theme_mode'] = Variable<String>(themeMode);
    map['balance_blur'] = Variable<bool>(balanceBlur);
    map['app_lock_enabled'] = Variable<bool>(appLockEnabled);
    map['notification_permission_asked'] = Variable<bool>(
      notificationPermissionAsked,
    );
    map['notification_sort_used'] = Variable<bool>(notificationSortUsed);
    map['show_wally'] = Variable<bool>(showWally);
    map['hide_top_amount'] = Variable<bool>(hideTopAmount);
    map['guides_seen'] = Variable<String>(guidesSeen);
    map['daily_reminder_enabled'] = Variable<bool>(dailyReminderEnabled);
    map['daily_reminder_minute'] = Variable<int>(dailyReminderMinute);
    return map;
  }

  AppStateCompanion toCompanion(bool nullToAbsent) {
    return AppStateCompanion(
      id: Value(id),
      onboardingDone: Value(onboardingDone),
      smsPermissionState: Value(smsPermissionState),
      lastInboxScanAt: lastInboxScanAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastInboxScanAt),
      themeMode: Value(themeMode),
      balanceBlur: Value(balanceBlur),
      appLockEnabled: Value(appLockEnabled),
      notificationPermissionAsked: Value(notificationPermissionAsked),
      notificationSortUsed: Value(notificationSortUsed),
      showWally: Value(showWally),
      hideTopAmount: Value(hideTopAmount),
      guidesSeen: Value(guidesSeen),
      dailyReminderEnabled: Value(dailyReminderEnabled),
      dailyReminderMinute: Value(dailyReminderMinute),
    );
  }

  factory AppStateData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppStateData(
      id: serializer.fromJson<int>(json['id']),
      onboardingDone: serializer.fromJson<bool>(json['onboardingDone']),
      smsPermissionState: $AppStateTable.$convertersmsPermissionState.fromJson(
        serializer.fromJson<String>(json['smsPermissionState']),
      ),
      lastInboxScanAt: serializer.fromJson<int?>(json['lastInboxScanAt']),
      themeMode: serializer.fromJson<String>(json['themeMode']),
      balanceBlur: serializer.fromJson<bool>(json['balanceBlur']),
      appLockEnabled: serializer.fromJson<bool>(json['appLockEnabled']),
      notificationPermissionAsked: serializer.fromJson<bool>(
        json['notificationPermissionAsked'],
      ),
      notificationSortUsed: serializer.fromJson<bool>(
        json['notificationSortUsed'],
      ),
      showWally: serializer.fromJson<bool>(json['showWally']),
      hideTopAmount: serializer.fromJson<bool>(json['hideTopAmount']),
      guidesSeen: serializer.fromJson<String>(json['guidesSeen']),
      dailyReminderEnabled: serializer.fromJson<bool>(
        json['dailyReminderEnabled'],
      ),
      dailyReminderMinute: serializer.fromJson<int>(
        json['dailyReminderMinute'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'onboardingDone': serializer.toJson<bool>(onboardingDone),
      'smsPermissionState': serializer.toJson<String>(
        $AppStateTable.$convertersmsPermissionState.toJson(smsPermissionState),
      ),
      'lastInboxScanAt': serializer.toJson<int?>(lastInboxScanAt),
      'themeMode': serializer.toJson<String>(themeMode),
      'balanceBlur': serializer.toJson<bool>(balanceBlur),
      'appLockEnabled': serializer.toJson<bool>(appLockEnabled),
      'notificationPermissionAsked': serializer.toJson<bool>(
        notificationPermissionAsked,
      ),
      'notificationSortUsed': serializer.toJson<bool>(notificationSortUsed),
      'showWally': serializer.toJson<bool>(showWally),
      'hideTopAmount': serializer.toJson<bool>(hideTopAmount),
      'guidesSeen': serializer.toJson<String>(guidesSeen),
      'dailyReminderEnabled': serializer.toJson<bool>(dailyReminderEnabled),
      'dailyReminderMinute': serializer.toJson<int>(dailyReminderMinute),
    };
  }

  AppStateData copyWith({
    int? id,
    bool? onboardingDone,
    SmsPermissionState? smsPermissionState,
    Value<int?> lastInboxScanAt = const Value.absent(),
    String? themeMode,
    bool? balanceBlur,
    bool? appLockEnabled,
    bool? notificationPermissionAsked,
    bool? notificationSortUsed,
    bool? showWally,
    bool? hideTopAmount,
    String? guidesSeen,
    bool? dailyReminderEnabled,
    int? dailyReminderMinute,
  }) => AppStateData(
    id: id ?? this.id,
    onboardingDone: onboardingDone ?? this.onboardingDone,
    smsPermissionState: smsPermissionState ?? this.smsPermissionState,
    lastInboxScanAt: lastInboxScanAt.present
        ? lastInboxScanAt.value
        : this.lastInboxScanAt,
    themeMode: themeMode ?? this.themeMode,
    balanceBlur: balanceBlur ?? this.balanceBlur,
    appLockEnabled: appLockEnabled ?? this.appLockEnabled,
    notificationPermissionAsked:
        notificationPermissionAsked ?? this.notificationPermissionAsked,
    notificationSortUsed: notificationSortUsed ?? this.notificationSortUsed,
    showWally: showWally ?? this.showWally,
    hideTopAmount: hideTopAmount ?? this.hideTopAmount,
    guidesSeen: guidesSeen ?? this.guidesSeen,
    dailyReminderEnabled: dailyReminderEnabled ?? this.dailyReminderEnabled,
    dailyReminderMinute: dailyReminderMinute ?? this.dailyReminderMinute,
  );
  AppStateData copyWithCompanion(AppStateCompanion data) {
    return AppStateData(
      id: data.id.present ? data.id.value : this.id,
      onboardingDone: data.onboardingDone.present
          ? data.onboardingDone.value
          : this.onboardingDone,
      smsPermissionState: data.smsPermissionState.present
          ? data.smsPermissionState.value
          : this.smsPermissionState,
      lastInboxScanAt: data.lastInboxScanAt.present
          ? data.lastInboxScanAt.value
          : this.lastInboxScanAt,
      themeMode: data.themeMode.present ? data.themeMode.value : this.themeMode,
      balanceBlur: data.balanceBlur.present
          ? data.balanceBlur.value
          : this.balanceBlur,
      appLockEnabled: data.appLockEnabled.present
          ? data.appLockEnabled.value
          : this.appLockEnabled,
      notificationPermissionAsked: data.notificationPermissionAsked.present
          ? data.notificationPermissionAsked.value
          : this.notificationPermissionAsked,
      notificationSortUsed: data.notificationSortUsed.present
          ? data.notificationSortUsed.value
          : this.notificationSortUsed,
      showWally: data.showWally.present ? data.showWally.value : this.showWally,
      hideTopAmount: data.hideTopAmount.present
          ? data.hideTopAmount.value
          : this.hideTopAmount,
      guidesSeen: data.guidesSeen.present
          ? data.guidesSeen.value
          : this.guidesSeen,
      dailyReminderEnabled: data.dailyReminderEnabled.present
          ? data.dailyReminderEnabled.value
          : this.dailyReminderEnabled,
      dailyReminderMinute: data.dailyReminderMinute.present
          ? data.dailyReminderMinute.value
          : this.dailyReminderMinute,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppStateData(')
          ..write('id: $id, ')
          ..write('onboardingDone: $onboardingDone, ')
          ..write('smsPermissionState: $smsPermissionState, ')
          ..write('lastInboxScanAt: $lastInboxScanAt, ')
          ..write('themeMode: $themeMode, ')
          ..write('balanceBlur: $balanceBlur, ')
          ..write('appLockEnabled: $appLockEnabled, ')
          ..write('notificationPermissionAsked: $notificationPermissionAsked, ')
          ..write('notificationSortUsed: $notificationSortUsed, ')
          ..write('showWally: $showWally, ')
          ..write('hideTopAmount: $hideTopAmount, ')
          ..write('guidesSeen: $guidesSeen, ')
          ..write('dailyReminderEnabled: $dailyReminderEnabled, ')
          ..write('dailyReminderMinute: $dailyReminderMinute')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    onboardingDone,
    smsPermissionState,
    lastInboxScanAt,
    themeMode,
    balanceBlur,
    appLockEnabled,
    notificationPermissionAsked,
    notificationSortUsed,
    showWally,
    hideTopAmount,
    guidesSeen,
    dailyReminderEnabled,
    dailyReminderMinute,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppStateData &&
          other.id == this.id &&
          other.onboardingDone == this.onboardingDone &&
          other.smsPermissionState == this.smsPermissionState &&
          other.lastInboxScanAt == this.lastInboxScanAt &&
          other.themeMode == this.themeMode &&
          other.balanceBlur == this.balanceBlur &&
          other.appLockEnabled == this.appLockEnabled &&
          other.notificationPermissionAsked ==
              this.notificationPermissionAsked &&
          other.notificationSortUsed == this.notificationSortUsed &&
          other.showWally == this.showWally &&
          other.hideTopAmount == this.hideTopAmount &&
          other.guidesSeen == this.guidesSeen &&
          other.dailyReminderEnabled == this.dailyReminderEnabled &&
          other.dailyReminderMinute == this.dailyReminderMinute);
}

class AppStateCompanion extends UpdateCompanion<AppStateData> {
  final Value<int> id;
  final Value<bool> onboardingDone;
  final Value<SmsPermissionState> smsPermissionState;
  final Value<int?> lastInboxScanAt;
  final Value<String> themeMode;
  final Value<bool> balanceBlur;
  final Value<bool> appLockEnabled;
  final Value<bool> notificationPermissionAsked;
  final Value<bool> notificationSortUsed;
  final Value<bool> showWally;
  final Value<bool> hideTopAmount;
  final Value<String> guidesSeen;
  final Value<bool> dailyReminderEnabled;
  final Value<int> dailyReminderMinute;
  const AppStateCompanion({
    this.id = const Value.absent(),
    this.onboardingDone = const Value.absent(),
    this.smsPermissionState = const Value.absent(),
    this.lastInboxScanAt = const Value.absent(),
    this.themeMode = const Value.absent(),
    this.balanceBlur = const Value.absent(),
    this.appLockEnabled = const Value.absent(),
    this.notificationPermissionAsked = const Value.absent(),
    this.notificationSortUsed = const Value.absent(),
    this.showWally = const Value.absent(),
    this.hideTopAmount = const Value.absent(),
    this.guidesSeen = const Value.absent(),
    this.dailyReminderEnabled = const Value.absent(),
    this.dailyReminderMinute = const Value.absent(),
  });
  AppStateCompanion.insert({
    this.id = const Value.absent(),
    this.onboardingDone = const Value.absent(),
    this.smsPermissionState = const Value.absent(),
    this.lastInboxScanAt = const Value.absent(),
    this.themeMode = const Value.absent(),
    this.balanceBlur = const Value.absent(),
    this.appLockEnabled = const Value.absent(),
    this.notificationPermissionAsked = const Value.absent(),
    this.notificationSortUsed = const Value.absent(),
    this.showWally = const Value.absent(),
    this.hideTopAmount = const Value.absent(),
    this.guidesSeen = const Value.absent(),
    this.dailyReminderEnabled = const Value.absent(),
    this.dailyReminderMinute = const Value.absent(),
  });
  static Insertable<AppStateData> custom({
    Expression<int>? id,
    Expression<bool>? onboardingDone,
    Expression<String>? smsPermissionState,
    Expression<int>? lastInboxScanAt,
    Expression<String>? themeMode,
    Expression<bool>? balanceBlur,
    Expression<bool>? appLockEnabled,
    Expression<bool>? notificationPermissionAsked,
    Expression<bool>? notificationSortUsed,
    Expression<bool>? showWally,
    Expression<bool>? hideTopAmount,
    Expression<String>? guidesSeen,
    Expression<bool>? dailyReminderEnabled,
    Expression<int>? dailyReminderMinute,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (onboardingDone != null) 'onboarding_done': onboardingDone,
      if (smsPermissionState != null)
        'sms_permission_state': smsPermissionState,
      if (lastInboxScanAt != null) 'last_inbox_scan_at': lastInboxScanAt,
      if (themeMode != null) 'theme_mode': themeMode,
      if (balanceBlur != null) 'balance_blur': balanceBlur,
      if (appLockEnabled != null) 'app_lock_enabled': appLockEnabled,
      if (notificationPermissionAsked != null)
        'notification_permission_asked': notificationPermissionAsked,
      if (notificationSortUsed != null)
        'notification_sort_used': notificationSortUsed,
      if (showWally != null) 'show_wally': showWally,
      if (hideTopAmount != null) 'hide_top_amount': hideTopAmount,
      if (guidesSeen != null) 'guides_seen': guidesSeen,
      if (dailyReminderEnabled != null)
        'daily_reminder_enabled': dailyReminderEnabled,
      if (dailyReminderMinute != null)
        'daily_reminder_minute': dailyReminderMinute,
    });
  }

  AppStateCompanion copyWith({
    Value<int>? id,
    Value<bool>? onboardingDone,
    Value<SmsPermissionState>? smsPermissionState,
    Value<int?>? lastInboxScanAt,
    Value<String>? themeMode,
    Value<bool>? balanceBlur,
    Value<bool>? appLockEnabled,
    Value<bool>? notificationPermissionAsked,
    Value<bool>? notificationSortUsed,
    Value<bool>? showWally,
    Value<bool>? hideTopAmount,
    Value<String>? guidesSeen,
    Value<bool>? dailyReminderEnabled,
    Value<int>? dailyReminderMinute,
  }) {
    return AppStateCompanion(
      id: id ?? this.id,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      smsPermissionState: smsPermissionState ?? this.smsPermissionState,
      lastInboxScanAt: lastInboxScanAt ?? this.lastInboxScanAt,
      themeMode: themeMode ?? this.themeMode,
      balanceBlur: balanceBlur ?? this.balanceBlur,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      notificationPermissionAsked:
          notificationPermissionAsked ?? this.notificationPermissionAsked,
      notificationSortUsed: notificationSortUsed ?? this.notificationSortUsed,
      showWally: showWally ?? this.showWally,
      hideTopAmount: hideTopAmount ?? this.hideTopAmount,
      guidesSeen: guidesSeen ?? this.guidesSeen,
      dailyReminderEnabled: dailyReminderEnabled ?? this.dailyReminderEnabled,
      dailyReminderMinute: dailyReminderMinute ?? this.dailyReminderMinute,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (onboardingDone.present) {
      map['onboarding_done'] = Variable<bool>(onboardingDone.value);
    }
    if (smsPermissionState.present) {
      map['sms_permission_state'] = Variable<String>(
        $AppStateTable.$convertersmsPermissionState.toSql(
          smsPermissionState.value,
        ),
      );
    }
    if (lastInboxScanAt.present) {
      map['last_inbox_scan_at'] = Variable<int>(lastInboxScanAt.value);
    }
    if (themeMode.present) {
      map['theme_mode'] = Variable<String>(themeMode.value);
    }
    if (balanceBlur.present) {
      map['balance_blur'] = Variable<bool>(balanceBlur.value);
    }
    if (appLockEnabled.present) {
      map['app_lock_enabled'] = Variable<bool>(appLockEnabled.value);
    }
    if (notificationPermissionAsked.present) {
      map['notification_permission_asked'] = Variable<bool>(
        notificationPermissionAsked.value,
      );
    }
    if (notificationSortUsed.present) {
      map['notification_sort_used'] = Variable<bool>(
        notificationSortUsed.value,
      );
    }
    if (showWally.present) {
      map['show_wally'] = Variable<bool>(showWally.value);
    }
    if (hideTopAmount.present) {
      map['hide_top_amount'] = Variable<bool>(hideTopAmount.value);
    }
    if (guidesSeen.present) {
      map['guides_seen'] = Variable<String>(guidesSeen.value);
    }
    if (dailyReminderEnabled.present) {
      map['daily_reminder_enabled'] = Variable<bool>(
        dailyReminderEnabled.value,
      );
    }
    if (dailyReminderMinute.present) {
      map['daily_reminder_minute'] = Variable<int>(dailyReminderMinute.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppStateCompanion(')
          ..write('id: $id, ')
          ..write('onboardingDone: $onboardingDone, ')
          ..write('smsPermissionState: $smsPermissionState, ')
          ..write('lastInboxScanAt: $lastInboxScanAt, ')
          ..write('themeMode: $themeMode, ')
          ..write('balanceBlur: $balanceBlur, ')
          ..write('appLockEnabled: $appLockEnabled, ')
          ..write('notificationPermissionAsked: $notificationPermissionAsked, ')
          ..write('notificationSortUsed: $notificationSortUsed, ')
          ..write('showWally: $showWally, ')
          ..write('hideTopAmount: $hideTopAmount, ')
          ..write('guidesSeen: $guidesSeen, ')
          ..write('dailyReminderEnabled: $dailyReminderEnabled, ')
          ..write('dailyReminderMinute: $dailyReminderMinute')
          ..write(')'))
        .toString();
  }
}

abstract class _$WallyDatabase extends GeneratedDatabase {
  _$WallyDatabase(QueryExecutor e) : super(e);
  $WallyDatabaseManager get managers => $WallyDatabaseManager(this);
  late final $RawMessagesTable rawMessages = $RawMessagesTable(this);
  late final $TransactionsTable transactions = $TransactionsTable(this);
  late final $CategoriesTable categories = $CategoriesTable(this);
  late final $CategoryRulesTable categoryRules = $CategoryRulesTable(this);
  late final $BudgetPlanTable budgetPlan = $BudgetPlanTable(this);
  late final $AppStateTable appState = $AppStateTable(this);
  late final RawMessageDao rawMessageDao = RawMessageDao(this as WallyDatabase);
  late final TransactionDao transactionDao = TransactionDao(
    this as WallyDatabase,
  );
  late final CategoryDao categoryDao = CategoryDao(this as WallyDatabase);
  late final AppStateDao appStateDao = AppStateDao(this as WallyDatabase);
  late final BudgetPlanDao budgetPlanDao = BudgetPlanDao(this as WallyDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    rawMessages,
    transactions,
    categories,
    categoryRules,
    budgetPlan,
    appState,
  ];
}

typedef $$RawMessagesTableCreateCompanionBuilder =
    RawMessagesCompanion Function({
      required String id,
      Value<int?> smsId,
      required String sender,
      required String body,
      required String bodyHash,
      required int receivedAt,
      required ParseStatus parseStatus,
      required int parserVersion,
      Value<String?> transactionId,
      Value<int> rowid,
    });
typedef $$RawMessagesTableUpdateCompanionBuilder =
    RawMessagesCompanion Function({
      Value<String> id,
      Value<int?> smsId,
      Value<String> sender,
      Value<String> body,
      Value<String> bodyHash,
      Value<int> receivedAt,
      Value<ParseStatus> parseStatus,
      Value<int> parserVersion,
      Value<String?> transactionId,
      Value<int> rowid,
    });

class $$RawMessagesTableFilterComposer
    extends Composer<_$WallyDatabase, $RawMessagesTable> {
  $$RawMessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get smsId => $composableBuilder(
    column: $table.smsId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sender => $composableBuilder(
    column: $table.sender,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bodyHash => $composableBuilder(
    column: $table.bodyHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get receivedAt => $composableBuilder(
    column: $table.receivedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ParseStatus, ParseStatus, String>
  get parseStatus => $composableBuilder(
    column: $table.parseStatus,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get parserVersion => $composableBuilder(
    column: $table.parserVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transactionId => $composableBuilder(
    column: $table.transactionId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RawMessagesTableOrderingComposer
    extends Composer<_$WallyDatabase, $RawMessagesTable> {
  $$RawMessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get smsId => $composableBuilder(
    column: $table.smsId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sender => $composableBuilder(
    column: $table.sender,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bodyHash => $composableBuilder(
    column: $table.bodyHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get receivedAt => $composableBuilder(
    column: $table.receivedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parseStatus => $composableBuilder(
    column: $table.parseStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get parserVersion => $composableBuilder(
    column: $table.parserVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transactionId => $composableBuilder(
    column: $table.transactionId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RawMessagesTableAnnotationComposer
    extends Composer<_$WallyDatabase, $RawMessagesTable> {
  $$RawMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get smsId =>
      $composableBuilder(column: $table.smsId, builder: (column) => column);

  GeneratedColumn<String> get sender =>
      $composableBuilder(column: $table.sender, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get bodyHash =>
      $composableBuilder(column: $table.bodyHash, builder: (column) => column);

  GeneratedColumn<int> get receivedAt => $composableBuilder(
    column: $table.receivedAt,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<ParseStatus, String> get parseStatus =>
      $composableBuilder(
        column: $table.parseStatus,
        builder: (column) => column,
      );

  GeneratedColumn<int> get parserVersion => $composableBuilder(
    column: $table.parserVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get transactionId => $composableBuilder(
    column: $table.transactionId,
    builder: (column) => column,
  );
}

class $$RawMessagesTableTableManager
    extends
        RootTableManager<
          _$WallyDatabase,
          $RawMessagesTable,
          RawMessage,
          $$RawMessagesTableFilterComposer,
          $$RawMessagesTableOrderingComposer,
          $$RawMessagesTableAnnotationComposer,
          $$RawMessagesTableCreateCompanionBuilder,
          $$RawMessagesTableUpdateCompanionBuilder,
          (
            RawMessage,
            BaseReferences<_$WallyDatabase, $RawMessagesTable, RawMessage>,
          ),
          RawMessage,
          PrefetchHooks Function()
        > {
  $$RawMessagesTableTableManager(_$WallyDatabase db, $RawMessagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RawMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RawMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RawMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int?> smsId = const Value.absent(),
                Value<String> sender = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String> bodyHash = const Value.absent(),
                Value<int> receivedAt = const Value.absent(),
                Value<ParseStatus> parseStatus = const Value.absent(),
                Value<int> parserVersion = const Value.absent(),
                Value<String?> transactionId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RawMessagesCompanion(
                id: id,
                smsId: smsId,
                sender: sender,
                body: body,
                bodyHash: bodyHash,
                receivedAt: receivedAt,
                parseStatus: parseStatus,
                parserVersion: parserVersion,
                transactionId: transactionId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<int?> smsId = const Value.absent(),
                required String sender,
                required String body,
                required String bodyHash,
                required int receivedAt,
                required ParseStatus parseStatus,
                required int parserVersion,
                Value<String?> transactionId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RawMessagesCompanion.insert(
                id: id,
                smsId: smsId,
                sender: sender,
                body: body,
                bodyHash: bodyHash,
                receivedAt: receivedAt,
                parseStatus: parseStatus,
                parserVersion: parserVersion,
                transactionId: transactionId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RawMessagesTable, RawMessage>(table),
                  BaseReferences<
                    _$WallyDatabase,
                    $RawMessagesTable,
                    RawMessage
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RawMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$WallyDatabase,
      $RawMessagesTable,
      RawMessage,
      $$RawMessagesTableFilterComposer,
      $$RawMessagesTableOrderingComposer,
      $$RawMessagesTableAnnotationComposer,
      $$RawMessagesTableCreateCompanionBuilder,
      $$RawMessagesTableUpdateCompanionBuilder,
      (
        RawMessage,
        BaseReferences<_$WallyDatabase, $RawMessagesTable, RawMessage>,
      ),
      RawMessage,
      PrefetchHooks Function()
    >;
typedef $$TransactionsTableCreateCompanionBuilder =
    TransactionsCompanion Function({
      required String id,
      required String provider,
      Value<String?> providerTxnId,
      required String dedupKey,
      Value<TransactionType?> type,
      required Direction direction,
      required int amountPesewas,
      Value<int> feePesewas,
      Value<int> taxPesewas,
      Value<int?> balanceAfterPesewas,
      Value<String?> counterpartyName,
      Value<String?> counterpartyId,
      Value<String?> reference,
      required int occurredAt,
      required String categoryId,
      Value<String?> note,
      required TxnSource source,
      Value<bool> drawFromCashPool,
      Value<bool> userEdited,
      Value<int?> editedAt,
      required int createdAt,
      required int updatedAt,
      Value<int?> deletedAt,
      Value<int> rowid,
    });
typedef $$TransactionsTableUpdateCompanionBuilder =
    TransactionsCompanion Function({
      Value<String> id,
      Value<String> provider,
      Value<String?> providerTxnId,
      Value<String> dedupKey,
      Value<TransactionType?> type,
      Value<Direction> direction,
      Value<int> amountPesewas,
      Value<int> feePesewas,
      Value<int> taxPesewas,
      Value<int?> balanceAfterPesewas,
      Value<String?> counterpartyName,
      Value<String?> counterpartyId,
      Value<String?> reference,
      Value<int> occurredAt,
      Value<String> categoryId,
      Value<String?> note,
      Value<TxnSource> source,
      Value<bool> drawFromCashPool,
      Value<bool> userEdited,
      Value<int?> editedAt,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int?> deletedAt,
      Value<int> rowid,
    });

class $$TransactionsTableFilterComposer
    extends Composer<_$WallyDatabase, $TransactionsTable> {
  $$TransactionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get provider => $composableBuilder(
    column: $table.provider,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get providerTxnId => $composableBuilder(
    column: $table.providerTxnId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dedupKey => $composableBuilder(
    column: $table.dedupKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TransactionType?, TransactionType, String>
  get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<Direction, Direction, String> get direction =>
      $composableBuilder(
        column: $table.direction,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get amountPesewas => $composableBuilder(
    column: $table.amountPesewas,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get feePesewas => $composableBuilder(
    column: $table.feePesewas,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get taxPesewas => $composableBuilder(
    column: $table.taxPesewas,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get balanceAfterPesewas => $composableBuilder(
    column: $table.balanceAfterPesewas,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get counterpartyName => $composableBuilder(
    column: $table.counterpartyName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get counterpartyId => $composableBuilder(
    column: $table.counterpartyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reference => $composableBuilder(
    column: $table.reference,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TxnSource, TxnSource, String> get source =>
      $composableBuilder(
        column: $table.source,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get drawFromCashPool => $composableBuilder(
    column: $table.drawFromCashPool,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get userEdited => $composableBuilder(
    column: $table.userEdited,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get editedAt => $composableBuilder(
    column: $table.editedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TransactionsTableOrderingComposer
    extends Composer<_$WallyDatabase, $TransactionsTable> {
  $$TransactionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get provider => $composableBuilder(
    column: $table.provider,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get providerTxnId => $composableBuilder(
    column: $table.providerTxnId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dedupKey => $composableBuilder(
    column: $table.dedupKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amountPesewas => $composableBuilder(
    column: $table.amountPesewas,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get feePesewas => $composableBuilder(
    column: $table.feePesewas,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get taxPesewas => $composableBuilder(
    column: $table.taxPesewas,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get balanceAfterPesewas => $composableBuilder(
    column: $table.balanceAfterPesewas,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get counterpartyName => $composableBuilder(
    column: $table.counterpartyName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get counterpartyId => $composableBuilder(
    column: $table.counterpartyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reference => $composableBuilder(
    column: $table.reference,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get drawFromCashPool => $composableBuilder(
    column: $table.drawFromCashPool,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get userEdited => $composableBuilder(
    column: $table.userEdited,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get editedAt => $composableBuilder(
    column: $table.editedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TransactionsTableAnnotationComposer
    extends Composer<_$WallyDatabase, $TransactionsTable> {
  $$TransactionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get provider =>
      $composableBuilder(column: $table.provider, builder: (column) => column);

  GeneratedColumn<String> get providerTxnId => $composableBuilder(
    column: $table.providerTxnId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dedupKey =>
      $composableBuilder(column: $table.dedupKey, builder: (column) => column);

  GeneratedColumnWithTypeConverter<TransactionType?, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Direction, String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<int> get amountPesewas => $composableBuilder(
    column: $table.amountPesewas,
    builder: (column) => column,
  );

  GeneratedColumn<int> get feePesewas => $composableBuilder(
    column: $table.feePesewas,
    builder: (column) => column,
  );

  GeneratedColumn<int> get taxPesewas => $composableBuilder(
    column: $table.taxPesewas,
    builder: (column) => column,
  );

  GeneratedColumn<int> get balanceAfterPesewas => $composableBuilder(
    column: $table.balanceAfterPesewas,
    builder: (column) => column,
  );

  GeneratedColumn<String> get counterpartyName => $composableBuilder(
    column: $table.counterpartyName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get counterpartyId => $composableBuilder(
    column: $table.counterpartyId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reference =>
      $composableBuilder(column: $table.reference, builder: (column) => column);

  GeneratedColumn<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumnWithTypeConverter<TxnSource, String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<bool> get drawFromCashPool => $composableBuilder(
    column: $table.drawFromCashPool,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get userEdited => $composableBuilder(
    column: $table.userEdited,
    builder: (column) => column,
  );

  GeneratedColumn<int> get editedAt =>
      $composableBuilder(column: $table.editedAt, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$TransactionsTableTableManager
    extends
        RootTableManager<
          _$WallyDatabase,
          $TransactionsTable,
          Transaction,
          $$TransactionsTableFilterComposer,
          $$TransactionsTableOrderingComposer,
          $$TransactionsTableAnnotationComposer,
          $$TransactionsTableCreateCompanionBuilder,
          $$TransactionsTableUpdateCompanionBuilder,
          (
            Transaction,
            BaseReferences<_$WallyDatabase, $TransactionsTable, Transaction>,
          ),
          Transaction,
          PrefetchHooks Function()
        > {
  $$TransactionsTableTableManager(_$WallyDatabase db, $TransactionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransactionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransactionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransactionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> provider = const Value.absent(),
                Value<String?> providerTxnId = const Value.absent(),
                Value<String> dedupKey = const Value.absent(),
                Value<TransactionType?> type = const Value.absent(),
                Value<Direction> direction = const Value.absent(),
                Value<int> amountPesewas = const Value.absent(),
                Value<int> feePesewas = const Value.absent(),
                Value<int> taxPesewas = const Value.absent(),
                Value<int?> balanceAfterPesewas = const Value.absent(),
                Value<String?> counterpartyName = const Value.absent(),
                Value<String?> counterpartyId = const Value.absent(),
                Value<String?> reference = const Value.absent(),
                Value<int> occurredAt = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<TxnSource> source = const Value.absent(),
                Value<bool> drawFromCashPool = const Value.absent(),
                Value<bool> userEdited = const Value.absent(),
                Value<int?> editedAt = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionsCompanion(
                id: id,
                provider: provider,
                providerTxnId: providerTxnId,
                dedupKey: dedupKey,
                type: type,
                direction: direction,
                amountPesewas: amountPesewas,
                feePesewas: feePesewas,
                taxPesewas: taxPesewas,
                balanceAfterPesewas: balanceAfterPesewas,
                counterpartyName: counterpartyName,
                counterpartyId: counterpartyId,
                reference: reference,
                occurredAt: occurredAt,
                categoryId: categoryId,
                note: note,
                source: source,
                drawFromCashPool: drawFromCashPool,
                userEdited: userEdited,
                editedAt: editedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String provider,
                Value<String?> providerTxnId = const Value.absent(),
                required String dedupKey,
                Value<TransactionType?> type = const Value.absent(),
                required Direction direction,
                required int amountPesewas,
                Value<int> feePesewas = const Value.absent(),
                Value<int> taxPesewas = const Value.absent(),
                Value<int?> balanceAfterPesewas = const Value.absent(),
                Value<String?> counterpartyName = const Value.absent(),
                Value<String?> counterpartyId = const Value.absent(),
                Value<String?> reference = const Value.absent(),
                required int occurredAt,
                required String categoryId,
                Value<String?> note = const Value.absent(),
                required TxnSource source,
                Value<bool> drawFromCashPool = const Value.absent(),
                Value<bool> userEdited = const Value.absent(),
                Value<int?> editedAt = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionsCompanion.insert(
                id: id,
                provider: provider,
                providerTxnId: providerTxnId,
                dedupKey: dedupKey,
                type: type,
                direction: direction,
                amountPesewas: amountPesewas,
                feePesewas: feePesewas,
                taxPesewas: taxPesewas,
                balanceAfterPesewas: balanceAfterPesewas,
                counterpartyName: counterpartyName,
                counterpartyId: counterpartyId,
                reference: reference,
                occurredAt: occurredAt,
                categoryId: categoryId,
                note: note,
                source: source,
                drawFromCashPool: drawFromCashPool,
                userEdited: userEdited,
                editedAt: editedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TransactionsTable, Transaction>(table),
                  BaseReferences<
                    _$WallyDatabase,
                    $TransactionsTable,
                    Transaction
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TransactionsTableProcessedTableManager =
    ProcessedTableManager<
      _$WallyDatabase,
      $TransactionsTable,
      Transaction,
      $$TransactionsTableFilterComposer,
      $$TransactionsTableOrderingComposer,
      $$TransactionsTableAnnotationComposer,
      $$TransactionsTableCreateCompanionBuilder,
      $$TransactionsTableUpdateCompanionBuilder,
      (
        Transaction,
        BaseReferences<_$WallyDatabase, $TransactionsTable, Transaction>,
      ),
      Transaction,
      PrefetchHooks Function()
    >;
typedef $$CategoriesTableCreateCompanionBuilder = CategoriesCompanion Function({
  required String id,
  required String name,
  required String slug,
  required String icon,
  required String colorHex,
  required CategoryKind kind,
  Value<bool> excludeFromTotals,
  Value<bool> isDefault,
  Value<int> sortOrder,
  Value<int?> deletedAt,
  Value<int> rowid,
});
typedef $$CategoriesTableUpdateCompanionBuilder = CategoriesCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> slug,
  Value<String> icon,
  Value<String> colorHex,
  Value<CategoryKind> kind,
  Value<bool> excludeFromTotals,
  Value<bool> isDefault,
  Value<int> sortOrder,
  Value<int?> deletedAt,
  Value<int> rowid,
});

class $$CategoriesTableFilterComposer
    extends Composer<_$WallyDatabase, $CategoriesTable> {
  $$CategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get slug => $composableBuilder(
    column: $table.slug,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get colorHex => $composableBuilder(
    column: $table.colorHex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<CategoryKind, CategoryKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get excludeFromTotals => $composableBuilder(
    column: $table.excludeFromTotals,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CategoriesTableOrderingComposer
    extends Composer<_$WallyDatabase, $CategoriesTable> {
  $$CategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get slug => $composableBuilder(
    column: $table.slug,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colorHex => $composableBuilder(
    column: $table.colorHex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get excludeFromTotals => $composableBuilder(
    column: $table.excludeFromTotals,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoriesTableAnnotationComposer
    extends Composer<_$WallyDatabase, $CategoriesTable> {
  $$CategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get slug =>
      $composableBuilder(column: $table.slug, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get colorHex =>
      $composableBuilder(column: $table.colorHex, builder: (column) => column);

  GeneratedColumnWithTypeConverter<CategoryKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<bool> get excludeFromTotals => $composableBuilder(
    column: $table.excludeFromTotals,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$CategoriesTableTableManager
    extends
        RootTableManager<
          _$WallyDatabase,
          $CategoriesTable,
          Category,
          $$CategoriesTableFilterComposer,
          $$CategoriesTableOrderingComposer,
          $$CategoriesTableAnnotationComposer,
          $$CategoriesTableCreateCompanionBuilder,
          $$CategoriesTableUpdateCompanionBuilder,
          (
            Category,
            BaseReferences<_$WallyDatabase, $CategoriesTable, Category>,
          ),
          Category,
          PrefetchHooks Function()
        > {
  $$CategoriesTableTableManager(_$WallyDatabase db, $CategoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> slug = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<String> colorHex = const Value.absent(),
                Value<CategoryKind> kind = const Value.absent(),
                Value<bool> excludeFromTotals = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion(
                id: id,
                name: name,
                slug: slug,
                icon: icon,
                colorHex: colorHex,
                kind: kind,
                excludeFromTotals: excludeFromTotals,
                isDefault: isDefault,
                sortOrder: sortOrder,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String slug,
                required String icon,
                required String colorHex,
                required CategoryKind kind,
                Value<bool> excludeFromTotals = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion.insert(
                id: id,
                name: name,
                slug: slug,
                icon: icon,
                colorHex: colorHex,
                kind: kind,
                excludeFromTotals: excludeFromTotals,
                isDefault: isDefault,
                sortOrder: sortOrder,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoriesTable, Category>(table),
                  BaseReferences<_$WallyDatabase, $CategoriesTable, Category>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$WallyDatabase,
      $CategoriesTable,
      Category,
      $$CategoriesTableFilterComposer,
      $$CategoriesTableOrderingComposer,
      $$CategoriesTableAnnotationComposer,
      $$CategoriesTableCreateCompanionBuilder,
      $$CategoriesTableUpdateCompanionBuilder,
      (Category, BaseReferences<_$WallyDatabase, $CategoriesTable, Category>),
      Category,
      PrefetchHooks Function()
    >;
typedef $$CategoryRulesTableCreateCompanionBuilder =
    CategoryRulesCompanion Function({
      required String id,
      required MatchField matchField,
      required String matchValue,
      required String categoryId,
      required int createdAt,
      Value<int?> deletedAt,
      Value<int> rowid,
    });
typedef $$CategoryRulesTableUpdateCompanionBuilder =
    CategoryRulesCompanion Function({
      Value<String> id,
      Value<MatchField> matchField,
      Value<String> matchValue,
      Value<String> categoryId,
      Value<int> createdAt,
      Value<int?> deletedAt,
      Value<int> rowid,
    });

class $$CategoryRulesTableFilterComposer
    extends Composer<_$WallyDatabase, $CategoryRulesTable> {
  $$CategoryRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MatchField, MatchField, String>
  get matchField => $composableBuilder(
    column: $table.matchField,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get matchValue => $composableBuilder(
    column: $table.matchValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CategoryRulesTableOrderingComposer
    extends Composer<_$WallyDatabase, $CategoryRulesTable> {
  $$CategoryRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get matchField => $composableBuilder(
    column: $table.matchField,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get matchValue => $composableBuilder(
    column: $table.matchValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoryRulesTableAnnotationComposer
    extends Composer<_$WallyDatabase, $CategoryRulesTable> {
  $$CategoryRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MatchField, String> get matchField =>
      $composableBuilder(
        column: $table.matchField,
        builder: (column) => column,
      );

  GeneratedColumn<String> get matchValue => $composableBuilder(
    column: $table.matchValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$CategoryRulesTableTableManager
    extends
        RootTableManager<
          _$WallyDatabase,
          $CategoryRulesTable,
          CategoryRule,
          $$CategoryRulesTableFilterComposer,
          $$CategoryRulesTableOrderingComposer,
          $$CategoryRulesTableAnnotationComposer,
          $$CategoryRulesTableCreateCompanionBuilder,
          $$CategoryRulesTableUpdateCompanionBuilder,
          (
            CategoryRule,
            BaseReferences<_$WallyDatabase, $CategoryRulesTable, CategoryRule>,
          ),
          CategoryRule,
          PrefetchHooks Function()
        > {
  $$CategoryRulesTableTableManager(
    _$WallyDatabase db,
    $CategoryRulesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoryRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoryRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoryRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<MatchField> matchField = const Value.absent(),
                Value<String> matchValue = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryRulesCompanion(
                id: id,
                matchField: matchField,
                matchValue: matchValue,
                categoryId: categoryId,
                createdAt: createdAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required MatchField matchField,
                required String matchValue,
                required String categoryId,
                required int createdAt,
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryRulesCompanion.insert(
                id: id,
                matchField: matchField,
                matchValue: matchValue,
                categoryId: categoryId,
                createdAt: createdAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoryRulesTable, CategoryRule>(table),
                  BaseReferences<
                    _$WallyDatabase,
                    $CategoryRulesTable,
                    CategoryRule
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CategoryRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$WallyDatabase,
      $CategoryRulesTable,
      CategoryRule,
      $$CategoryRulesTableFilterComposer,
      $$CategoryRulesTableOrderingComposer,
      $$CategoryRulesTableAnnotationComposer,
      $$CategoryRulesTableCreateCompanionBuilder,
      $$CategoryRulesTableUpdateCompanionBuilder,
      (
        CategoryRule,
        BaseReferences<_$WallyDatabase, $CategoryRulesTable, CategoryRule>,
      ),
      CategoryRule,
      PrefetchHooks Function()
    >;
typedef $$BudgetPlanTableCreateCompanionBuilder = BudgetPlanCompanion Function({
  Value<int> id,
  Value<int> cycleStartDay,
  Value<int?> budgetPesewas,
});
typedef $$BudgetPlanTableUpdateCompanionBuilder = BudgetPlanCompanion Function({
  Value<int> id,
  Value<int> cycleStartDay,
  Value<int?> budgetPesewas,
});

class $$BudgetPlanTableFilterComposer
    extends Composer<_$WallyDatabase, $BudgetPlanTable> {
  $$BudgetPlanTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cycleStartDay => $composableBuilder(
    column: $table.cycleStartDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get budgetPesewas => $composableBuilder(
    column: $table.budgetPesewas,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BudgetPlanTableOrderingComposer
    extends Composer<_$WallyDatabase, $BudgetPlanTable> {
  $$BudgetPlanTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cycleStartDay => $composableBuilder(
    column: $table.cycleStartDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get budgetPesewas => $composableBuilder(
    column: $table.budgetPesewas,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BudgetPlanTableAnnotationComposer
    extends Composer<_$WallyDatabase, $BudgetPlanTable> {
  $$BudgetPlanTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get cycleStartDay => $composableBuilder(
    column: $table.cycleStartDay,
    builder: (column) => column,
  );

  GeneratedColumn<int> get budgetPesewas => $composableBuilder(
    column: $table.budgetPesewas,
    builder: (column) => column,
  );
}

class $$BudgetPlanTableTableManager
    extends
        RootTableManager<
          _$WallyDatabase,
          $BudgetPlanTable,
          BudgetPlanData,
          $$BudgetPlanTableFilterComposer,
          $$BudgetPlanTableOrderingComposer,
          $$BudgetPlanTableAnnotationComposer,
          $$BudgetPlanTableCreateCompanionBuilder,
          $$BudgetPlanTableUpdateCompanionBuilder,
          (
            BudgetPlanData,
            BaseReferences<_$WallyDatabase, $BudgetPlanTable, BudgetPlanData>,
          ),
          BudgetPlanData,
          PrefetchHooks Function()
        > {
  $$BudgetPlanTableTableManager(_$WallyDatabase db, $BudgetPlanTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BudgetPlanTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BudgetPlanTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BudgetPlanTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> cycleStartDay = const Value.absent(),
                Value<int?> budgetPesewas = const Value.absent(),
              }) => BudgetPlanCompanion(
                id: id,
                cycleStartDay: cycleStartDay,
                budgetPesewas: budgetPesewas,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> cycleStartDay = const Value.absent(),
                Value<int?> budgetPesewas = const Value.absent(),
              }) => BudgetPlanCompanion.insert(
                id: id,
                cycleStartDay: cycleStartDay,
                budgetPesewas: budgetPesewas,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BudgetPlanTable, BudgetPlanData>(table),
                  BaseReferences<
                    _$WallyDatabase,
                    $BudgetPlanTable,
                    BudgetPlanData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BudgetPlanTableProcessedTableManager =
    ProcessedTableManager<
      _$WallyDatabase,
      $BudgetPlanTable,
      BudgetPlanData,
      $$BudgetPlanTableFilterComposer,
      $$BudgetPlanTableOrderingComposer,
      $$BudgetPlanTableAnnotationComposer,
      $$BudgetPlanTableCreateCompanionBuilder,
      $$BudgetPlanTableUpdateCompanionBuilder,
      (
        BudgetPlanData,
        BaseReferences<_$WallyDatabase, $BudgetPlanTable, BudgetPlanData>,
      ),
      BudgetPlanData,
      PrefetchHooks Function()
    >;
typedef $$AppStateTableCreateCompanionBuilder = AppStateCompanion Function({
  Value<int> id,
  Value<bool> onboardingDone,
  Value<SmsPermissionState> smsPermissionState,
  Value<int?> lastInboxScanAt,
  Value<String> themeMode,
  Value<bool> balanceBlur,
  Value<bool> appLockEnabled,
  Value<bool> notificationPermissionAsked,
  Value<bool> notificationSortUsed,
  Value<bool> showWally,
  Value<bool> hideTopAmount,
  Value<String> guidesSeen,
  Value<bool> dailyReminderEnabled,
  Value<int> dailyReminderMinute,
});
typedef $$AppStateTableUpdateCompanionBuilder = AppStateCompanion Function({
  Value<int> id,
  Value<bool> onboardingDone,
  Value<SmsPermissionState> smsPermissionState,
  Value<int?> lastInboxScanAt,
  Value<String> themeMode,
  Value<bool> balanceBlur,
  Value<bool> appLockEnabled,
  Value<bool> notificationPermissionAsked,
  Value<bool> notificationSortUsed,
  Value<bool> showWally,
  Value<bool> hideTopAmount,
  Value<String> guidesSeen,
  Value<bool> dailyReminderEnabled,
  Value<int> dailyReminderMinute,
});

class $$AppStateTableFilterComposer
    extends Composer<_$WallyDatabase, $AppStateTable> {
  $$AppStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get onboardingDone => $composableBuilder(
    column: $table.onboardingDone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<SmsPermissionState, SmsPermissionState, String>
  get smsPermissionState => $composableBuilder(
    column: $table.smsPermissionState,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get lastInboxScanAt => $composableBuilder(
    column: $table.lastInboxScanAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get themeMode => $composableBuilder(
    column: $table.themeMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get balanceBlur => $composableBuilder(
    column: $table.balanceBlur,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get appLockEnabled => $composableBuilder(
    column: $table.appLockEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get notificationPermissionAsked => $composableBuilder(
    column: $table.notificationPermissionAsked,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get notificationSortUsed => $composableBuilder(
    column: $table.notificationSortUsed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showWally => $composableBuilder(
    column: $table.showWally,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hideTopAmount => $composableBuilder(
    column: $table.hideTopAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get guidesSeen => $composableBuilder(
    column: $table.guidesSeen,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dailyReminderEnabled => $composableBuilder(
    column: $table.dailyReminderEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dailyReminderMinute => $composableBuilder(
    column: $table.dailyReminderMinute,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppStateTableOrderingComposer
    extends Composer<_$WallyDatabase, $AppStateTable> {
  $$AppStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get onboardingDone => $composableBuilder(
    column: $table.onboardingDone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get smsPermissionState => $composableBuilder(
    column: $table.smsPermissionState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastInboxScanAt => $composableBuilder(
    column: $table.lastInboxScanAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get themeMode => $composableBuilder(
    column: $table.themeMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get balanceBlur => $composableBuilder(
    column: $table.balanceBlur,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get appLockEnabled => $composableBuilder(
    column: $table.appLockEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get notificationPermissionAsked => $composableBuilder(
    column: $table.notificationPermissionAsked,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get notificationSortUsed => $composableBuilder(
    column: $table.notificationSortUsed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showWally => $composableBuilder(
    column: $table.showWally,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hideTopAmount => $composableBuilder(
    column: $table.hideTopAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get guidesSeen => $composableBuilder(
    column: $table.guidesSeen,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dailyReminderEnabled => $composableBuilder(
    column: $table.dailyReminderEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dailyReminderMinute => $composableBuilder(
    column: $table.dailyReminderMinute,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppStateTableAnnotationComposer
    extends Composer<_$WallyDatabase, $AppStateTable> {
  $$AppStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<bool> get onboardingDone => $composableBuilder(
    column: $table.onboardingDone,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<SmsPermissionState, String>
  get smsPermissionState => $composableBuilder(
    column: $table.smsPermissionState,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastInboxScanAt => $composableBuilder(
    column: $table.lastInboxScanAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get themeMode =>
      $composableBuilder(column: $table.themeMode, builder: (column) => column);

  GeneratedColumn<bool> get balanceBlur => $composableBuilder(
    column: $table.balanceBlur,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get appLockEnabled => $composableBuilder(
    column: $table.appLockEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get notificationPermissionAsked => $composableBuilder(
    column: $table.notificationPermissionAsked,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get notificationSortUsed => $composableBuilder(
    column: $table.notificationSortUsed,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get showWally =>
      $composableBuilder(column: $table.showWally, builder: (column) => column);

  GeneratedColumn<bool> get hideTopAmount => $composableBuilder(
    column: $table.hideTopAmount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get guidesSeen => $composableBuilder(
    column: $table.guidesSeen,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get dailyReminderEnabled => $composableBuilder(
    column: $table.dailyReminderEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dailyReminderMinute => $composableBuilder(
    column: $table.dailyReminderMinute,
    builder: (column) => column,
  );
}

class $$AppStateTableTableManager
    extends
        RootTableManager<
          _$WallyDatabase,
          $AppStateTable,
          AppStateData,
          $$AppStateTableFilterComposer,
          $$AppStateTableOrderingComposer,
          $$AppStateTableAnnotationComposer,
          $$AppStateTableCreateCompanionBuilder,
          $$AppStateTableUpdateCompanionBuilder,
          (
            AppStateData,
            BaseReferences<_$WallyDatabase, $AppStateTable, AppStateData>,
          ),
          AppStateData,
          PrefetchHooks Function()
        > {
  $$AppStateTableTableManager(_$WallyDatabase db, $AppStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<bool> onboardingDone = const Value.absent(),
                Value<SmsPermissionState> smsPermissionState =
                    const Value.absent(),
                Value<int?> lastInboxScanAt = const Value.absent(),
                Value<String> themeMode = const Value.absent(),
                Value<bool> balanceBlur = const Value.absent(),
                Value<bool> appLockEnabled = const Value.absent(),
                Value<bool> notificationPermissionAsked = const Value.absent(),
                Value<bool> notificationSortUsed = const Value.absent(),
                Value<bool> showWally = const Value.absent(),
                Value<bool> hideTopAmount = const Value.absent(),
                Value<String> guidesSeen = const Value.absent(),
                Value<bool> dailyReminderEnabled = const Value.absent(),
                Value<int> dailyReminderMinute = const Value.absent(),
              }) => AppStateCompanion(
                id: id,
                onboardingDone: onboardingDone,
                smsPermissionState: smsPermissionState,
                lastInboxScanAt: lastInboxScanAt,
                themeMode: themeMode,
                balanceBlur: balanceBlur,
                appLockEnabled: appLockEnabled,
                notificationPermissionAsked: notificationPermissionAsked,
                notificationSortUsed: notificationSortUsed,
                showWally: showWally,
                hideTopAmount: hideTopAmount,
                guidesSeen: guidesSeen,
                dailyReminderEnabled: dailyReminderEnabled,
                dailyReminderMinute: dailyReminderMinute,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<bool> onboardingDone = const Value.absent(),
                Value<SmsPermissionState> smsPermissionState =
                    const Value.absent(),
                Value<int?> lastInboxScanAt = const Value.absent(),
                Value<String> themeMode = const Value.absent(),
                Value<bool> balanceBlur = const Value.absent(),
                Value<bool> appLockEnabled = const Value.absent(),
                Value<bool> notificationPermissionAsked = const Value.absent(),
                Value<bool> notificationSortUsed = const Value.absent(),
                Value<bool> showWally = const Value.absent(),
                Value<bool> hideTopAmount = const Value.absent(),
                Value<String> guidesSeen = const Value.absent(),
                Value<bool> dailyReminderEnabled = const Value.absent(),
                Value<int> dailyReminderMinute = const Value.absent(),
              }) => AppStateCompanion.insert(
                id: id,
                onboardingDone: onboardingDone,
                smsPermissionState: smsPermissionState,
                lastInboxScanAt: lastInboxScanAt,
                themeMode: themeMode,
                balanceBlur: balanceBlur,
                appLockEnabled: appLockEnabled,
                notificationPermissionAsked: notificationPermissionAsked,
                notificationSortUsed: notificationSortUsed,
                showWally: showWally,
                hideTopAmount: hideTopAmount,
                guidesSeen: guidesSeen,
                dailyReminderEnabled: dailyReminderEnabled,
                dailyReminderMinute: dailyReminderMinute,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppStateTable, AppStateData>(table),
                  BaseReferences<_$WallyDatabase, $AppStateTable, AppStateData>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppStateTableProcessedTableManager =
    ProcessedTableManager<
      _$WallyDatabase,
      $AppStateTable,
      AppStateData,
      $$AppStateTableFilterComposer,
      $$AppStateTableOrderingComposer,
      $$AppStateTableAnnotationComposer,
      $$AppStateTableCreateCompanionBuilder,
      $$AppStateTableUpdateCompanionBuilder,
      (
        AppStateData,
        BaseReferences<_$WallyDatabase, $AppStateTable, AppStateData>,
      ),
      AppStateData,
      PrefetchHooks Function()
    >;

class $WallyDatabaseManager {
  final _$WallyDatabase _db;
  $WallyDatabaseManager(this._db);
  $$RawMessagesTableTableManager get rawMessages =>
      $$RawMessagesTableTableManager(_db, _db.rawMessages);
  $$TransactionsTableTableManager get transactions =>
      $$TransactionsTableTableManager(_db, _db.transactions);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db, _db.categories);
  $$CategoryRulesTableTableManager get categoryRules =>
      $$CategoryRulesTableTableManager(_db, _db.categoryRules);
  $$BudgetPlanTableTableManager get budgetPlan =>
      $$BudgetPlanTableTableManager(_db, _db.budgetPlan);
  $$AppStateTableTableManager get appState =>
      $$AppStateTableTableManager(_db, _db.appState);
}
