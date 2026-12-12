import 'package:flutter/services.dart';

import 'sms_bridge.dart';

/// MethodChannel name shared with the Kotlin `SmsBridgePlugin`.
const String smsBridgeChannelName = 'com.wally/sms_bridge';

/// [SmsBridge] implementation backed by Flutter's [MethodChannel].
class MethodChannelSmsBridge implements SmsBridge {
  const MethodChannelSmsBridge({
    this.channel = const MethodChannel(smsBridgeChannelName),
  });

  final MethodChannel channel;

  @override
  Future<bool> checkPermission() async {
    final result = await channel.invokeMethod<String>('checkPermission');
    return result == 'granted';
  }

  @override
  Future<PermissionRequestOutcome> requestPermission() async {
    final result = await channel.invokeMethod<String>('requestPermission');
    return switch (result) {
      'granted' => PermissionRequestOutcome.granted,
      'restricted' => PermissionRequestOutcome.restricted,
      _ => PermissionRequestOutcome.denied,
    };
  }

  @override
  Future<bool> openAppSettings() async {
    final result = await channel.invokeMethod<bool>('openAppSettings');
    return result ?? false;
  }

  @override
  Future<int> openInboxCursor({
    required List<String> senders,
    int? sinceUtcMs,
  }) async {
    final count = await channel.invokeMethod<int>(
      'openInboxCursor',
      <String, Object?>{
        'senders': senders,
        'sinceUtcMs': sinceUtcMs,
      },
    );
    return count ?? 0;
  }

  @override
  Future<List<InboxSmsRecord>> nextInboxPage({int pageSize = 200}) async {
    final rawList = await channel.invokeMethod<List<dynamic>>(
      'nextInboxPage',
      <String, Object?>{'pageSize': pageSize},
    );
    if (rawList == null || rawList.isEmpty) {
      return const [];
    }
    return rawList.map(_decodeInboxRecord).toList(growable: false);
  }

  @override
  Future<void> closeInboxCursor() {
    return channel.invokeMethod<void>('closeInboxCursor');
  }

  @override
  Future<List<PendingSmsRecord>> stagePendingSms() async {
    final rawList = await channel.invokeMethod<List<dynamic>>(
      'stagePendingSms',
    );
    if (rawList == null || rawList.isEmpty) {
      return const [];
    }
    return rawList.map(_decodePendingRecord).toList(growable: false);
  }

  @override
  Future<void> ackPendingSms() {
    return channel.invokeMethod<void>('ackPendingSms');
  }

  @override
  Future<void> scheduleDailyCatchUp() {
    return channel.invokeMethod<void>('scheduleDailyCatchUp');
  }

  @override
  Future<void> postToSortNotification({
    required String txnId,
    required String amountFormatted,
    String? counterpartyName,
  }) {
    return channel.invokeMethod<void>(
      'postToSortNotification',
      <String, Object?>{
        'txnId': txnId,
        'amountFormatted': amountFormatted,
        'counterpartyName': counterpartyName,
      },
    );
  }

  @override
  Future<String?> consumeInitialSortTxnId() {
    return channel.invokeMethod<String>('consumeInitialSortTxnId');
  }

  @override
  Future<void> shareText({required String text, String? subject}) {
    return channel.invokeMethod<void>(
      'shareText',
      <String, Object?>{
        'text': text,
        'subject': subject,
      },
    );
  }

  @override
  Future<void> shareFile({
    required String filePath,
    required String mimeType,
    String? subject,
  }) {
    return channel.invokeMethod<void>(
      'shareFile',
      <String, Object?>{
        'filePath': filePath,
        'mimeType': mimeType,
        'subject': subject,
      },
    );
  }

  @override
  Future<void> clearPendingSmsQueue() {
    return channel.invokeMethod<void>('clearPendingSmsQueue');
  }

  @override
  Future<bool> canAuthenticateBiometric() async {
    final result =
        await channel.invokeMethod<bool>('canAuthenticateBiometric');
    return result ?? false;
  }

  @override
  Future<bool> authenticateBiometric({required String reason}) async {
    final result = await channel.invokeMethod<bool>(
      'authenticateBiometric',
      <String, Object?>{'reason': reason},
    );
    return result ?? false;
  }

  @override
  Future<void> setScreenSecure({required bool secure}) {
    return channel.invokeMethod<void>(
      'setScreenSecure',
      <String, Object?>{'secure': secure},
    );
  }

  @override
  Future<void> completeLiveDrain({required bool success}) {
    return channel.invokeMethod<void>(
      'completeLiveDrain',
      <String, Object?>{'success': success},
    );
  }

  static InboxSmsRecord _decodeInboxRecord(dynamic entry) {
    final map = Map<Object?, Object?>.from(entry as Map<Object?, Object?>);
    return InboxSmsRecord(
      smsId: (map['smsId'] as num).toInt(),
      address: map['address'] as String,
      body: map['body'] as String,
      dateUtcMs: (map['date'] as num).toInt(),
    );
  }

  static PendingSmsRecord _decodePendingRecord(dynamic entry) {
    final map = Map<Object?, Object?>.from(entry as Map<Object?, Object?>);
    return PendingSmsRecord(
      address: map['address'] as String,
      body: map['body'] as String,
      receivedAtUtcMs: (map['receivedAt'] as num).toInt(),
    );
  }
}
