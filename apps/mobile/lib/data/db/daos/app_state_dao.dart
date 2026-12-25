import 'package:drift/drift.dart';

import '../../../domain/wally_guide.dart';
import '../tables.dart';
import '../wally_database.dart';

part 'app_state_dao.g.dart';

@DriftAccessor(tables: [AppState])
class AppStateDao extends DatabaseAccessor<WallyDatabase>
    with _$AppStateDaoMixin {
  AppStateDao(super.db);

  Future<AppStateData> getState() {
    return (select(appState)..where((s) => s.id.equals(1))).getSingle();
  }

  Stream<AppStateData> watchState() {
    return (select(appState)..where((s) => s.id.equals(1))).watchSingle();
  }

  Future<void> setSmsPermissionState(SmsPermissionState state) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(smsPermissionState: Value(state)),
    );
  }

  Future<void> setOnboardingDone(bool done) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(onboardingDone: Value(done)),
    );
  }

  Future<void> updateLastInboxScanAt(int lastScanUtcMs) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(lastInboxScanAt: Value(lastScanUtcMs)),
    );
  }

  /// Hides or shows every amount, the one at the top of Today included.
  Future<void> setBalanceBlur(bool blur) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(balanceBlur: Value(blur), hideTopAmount: Value(blur)),
    );
  }

  /// Hides or shows only the amount at the top of Today.
  Future<void> setHideTopAmount(bool hide) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(hideTopAmount: Value(hide)),
    );
  }

  Future<void> markGuideSeen(WallyGuide guide) {
    return transaction(() async {
      final seen = parseGuidesSeen((await getState()).guidesSeen)..add(guide);
      await _writeGuidesSeen(seen.map((g) => g.name).join(','));
    });
  }

  Future<void> resetGuides() => _writeGuidesSeen('');

  Future<void> _writeGuidesSeen(String value) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(guidesSeen: Value(value)),
    );
  }

  Future<void> setShowWally(bool show) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(showWally: Value(show)),
    );
  }

  Future<void> setThemeMode(String mode) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(themeMode: Value(mode)),
    );
  }

  Future<void> setAppLockEnabled(bool enabled) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(appLockEnabled: Value(enabled)),
    );
  }

  Future<void> setNotificationPermissionAsked(bool asked) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(notificationPermissionAsked: Value(asked)),
    );
  }

  Future<void> setNotificationSortUsed(bool used) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(notificationSortUsed: Value(used)),
    );
  }

  Future<void> setDailyReminder({required bool enabled, int? minuteOfDay}) {
    return (update(appState)..where((s) => s.id.equals(1))).write(
      AppStateCompanion(
        dailyReminderEnabled: Value(enabled),
        dailyReminderMinute: Value.absentIfNull(minuteOfDay),
      ),
    );
  }
}
