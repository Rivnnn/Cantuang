import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/services/android_home_widget_service.dart';
import 'package:catat_uang/domain/entities/home_widget_snapshot.dart';
import 'package:catat_uang/domain/entities/streak_summary.dart';
import 'package:catat_uang/presentation/providers/funding_source_provider.dart';
import 'package:catat_uang/presentation/providers/reconciliation_and_report_provider.dart';
import 'package:catat_uang/presentation/providers/streak_and_reminder_provider.dart';

class HomeWidgetMaskNotifier extends AsyncNotifier<bool> {
  final AndroidHomeWidgetService _service = AndroidHomeWidgetService.instance;

  @override
  Future<bool> build() async {
    return _service.loadMaskBalancePreference();
  }

  Future<void> setMaskBalance(bool mask) async {
    await _service.saveMaskBalancePreference(mask);
    state = AsyncValue.data(mask);
    await ref.read(homeWidgetSyncControllerProvider).syncNow();
  }
}

final homeWidgetMaskProvider =
    AsyncNotifierProvider<HomeWidgetMaskNotifier, bool>(
  HomeWidgetMaskNotifier.new,
);

/// Provider yang menyusun snapshot terkini untuk widget layar utama
/// dan otomatis mendorong pembaruan ke Android Home Screen setiap kali saldo/streak berubah.
final homeWidgetSnapshotProvider = Provider<HomeWidgetSnapshot?>((ref) {
  final summaryAsync = ref.watch(walletSummaryProvider);
  final streakAsync = ref.watch(dailyStreakProvider);
  final maskAsync = ref.watch(homeWidgetMaskProvider);
  final reportAsync = ref.watch(monthlyReportProvider);

  final summary = summaryAsync.valueOrNull;
  if (summary == null) return null;

  final streak = streakAsync.valueOrNull ?? const StreakSummary.empty();
  final maskBalance = maskAsync.valueOrNull ?? false;
  final report = reportAsync.valueOrNull;

  final snapshot = HomeWidgetSnapshot.fromData(
    totalMoney: summary.totalMoney,
    activeSourcesCount: summary.activeSources.length,
    streak: streak,
    maskBalance: maskBalance,
    totalIncome: report?.currentSummary.totalIncome ?? 0,
    totalExpense: report?.currentSummary.totalExpense ?? 0,
  );

  Future.microtask(() {
    AndroidHomeWidgetService.instance.pushSnapshot(snapshot);
  });

  return snapshot;
});

class HomeWidgetSyncController {
  final Ref _ref;
  const HomeWidgetSyncController(this._ref);

  Future<bool> syncNow() async {
    final summary = _ref.read(walletSummaryProvider).valueOrNull;
    if (summary == null) return false;

    final streak =
        _ref.read(dailyStreakProvider).valueOrNull ?? const StreakSummary.empty();
    final maskBalance = _ref.read(homeWidgetMaskProvider).valueOrNull ?? false;
    final report = _ref.read(monthlyReportProvider).valueOrNull;

    final snapshot = HomeWidgetSnapshot.fromData(
      totalMoney: summary.totalMoney,
      activeSourcesCount: summary.activeSources.length,
      streak: streak,
      maskBalance: maskBalance,
      totalIncome: report?.currentSummary.totalIncome ?? 0,
      totalExpense: report?.currentSummary.totalExpense ?? 0,
    );

    await AndroidHomeWidgetService.instance.pushSnapshot(snapshot);
    return true;
  }
}

final homeWidgetSyncControllerProvider =
    Provider<HomeWidgetSyncController>((ref) {
  return HomeWidgetSyncController(ref);
});
