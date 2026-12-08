import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/services/reminder_notification_service.dart';
import 'package:catat_uang/domain/entities/streak_summary.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/streak_calculator.dart';
import 'package:catat_uang/presentation/providers/funding_source_provider.dart';

final dailyStreakProvider = Provider<AsyncValue<StreakSummary>>((ref) {
  final txsAsync = ref.watch(allActiveTransactionsStreamProvider);

  return txsAsync.whenData((List<Transaction> rows) {
    final domainTxs = rows
        .map(
          (t) => TransactionEntity(
        id: t.id,
        date: t.date,
        amount: t.amount,
        kind: TransactionKind.fromString(t.kind),
        sourceId: t.sourceId,
        targetSourceId: t.targetSourceId,
        categoryId: t.categoryId,
        note: t.note,
        createdAt: t.createdAt,
        deletedAt: t.deletedAt,
      ),
    )
        .toList(growable: false);

    const calculator = StreakCalculator();
    return calculator.hitungStreak(
      transactions: domainTxs,
      hariIni: DateTime.now(),
    );
  });
});

class ReminderSettingsNotifier extends AsyncNotifier<ReminderSettings> {
  final ReminderNotificationService _service =
      ReminderNotificationService.instance;

  @override
  Future<ReminderSettings> build() async {
    return _service.loadSettings();
  }

  Future<void> setEnabled(bool enabled) async {
    final current = state.value ?? const ReminderSettings.defaultSettings();
    if (enabled) {
      await _service.requestPermissionIfNeeded();
      await _service.scheduleDailyReminder(
        hour: current.hour,
        minute: current.minute,
      );
    } else {
      await _service.cancelDailyReminder();
    }

    final updated = current.copyWith(isEnabled: enabled);
    await _service.saveSettings(updated);
    state = AsyncValue.data(updated);
  }

  Future<void> updateTime({
    required int hour,
    required int minute,
  }) async {
    final current = state.value ?? const ReminderSettings.defaultSettings();
    final updated = current.copyWith(hour: hour, minute: minute);
    await _service.saveSettings(updated);

    if (updated.isEnabled) {
      await _service.scheduleDailyReminder(hour: hour, minute: minute);
    }

    state = AsyncValue.data(updated);
  }

  Future<void> sendTestNotification() async {
    await _service.showTestNotification();
  }
}

final reminderSettingsProvider =
AsyncNotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
  ReminderSettingsNotifier.new,
);