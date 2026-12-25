import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wally_mobile/app.dart';
// Keep dailyReminderEntrypoint reachable in AOT release snapshots.
// ignore: unused_import
import 'package:wally_mobile/ingest/daily_reminder_entrypoint.dart';
// Keep liveSmsDrainEntrypoint reachable in AOT release snapshots.
// ignore: unused_import
import 'package:wally_mobile/ingest/live_drain_entrypoint.dart';
// Keep notificationSortEntrypoint reachable in AOT release snapshots.
// ignore: unused_import
import 'package:wally_mobile/ingest/notification_sort_entrypoint.dart';

void main() {
  runApp(
    const ProviderScope(
      child: WallyApp(),
    ),
  );
}
