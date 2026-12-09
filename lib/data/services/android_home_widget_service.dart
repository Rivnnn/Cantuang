import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';
import 'package:catat_uang/domain/entities/home_widget_snapshot.dart';

class AndroidHomeWidgetService {
  AndroidHomeWidgetService._();

  static final AndroidHomeWidgetService instance =
      AndroidHomeWidgetService._();

  static const String androidProviderName = 'CatatUangWidgetProvider';

  static const String keyTotalBalance = 'total_balance';
  static const String keyActiveSources = 'active_sources_text';
  static const String keyStreakCount = 'streak_count_text';
  static const String keyStreakStatus = 'streak_status_text';
  static const String keyUpdatedAt = 'updated_at_text';
  static const String keyIncomeText = 'income_text';
  static const String keyExpenseText = 'expense_text';

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;
  }

  Future<File> _getPrefsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/catatuang_home_widget_prefs.json');
  }

  Future<bool> loadMaskBalancePreference() async {
    try {
      final file = await _getPrefsFile();
      if (!await file.exists()) return false;
      final raw = await file.readAsString();
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map['maskBalance'] as bool? ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveMaskBalancePreference(bool maskBalance) async {
    try {
      final file = await _getPrefsFile();
      await file.writeAsString(
        jsonEncode(<String, dynamic>{'maskBalance': maskBalance}),
        flush: true,
      );
    } catch (_) {
      // Abaikan jika penyimpanan dokumen tidak tersedia di lingkungan uji
    }
  }

  /// Mengirimkan data [snapshot] ke penyimpanan Android AppWidget dan memicu pembaruan tampilan.
  Future<void> pushSnapshot(HomeWidgetSnapshot snapshot) async {
    if (kIsWeb) return;
    try {
      await HomeWidget.saveWidgetData<String>(
        keyTotalBalance,
        snapshot.totalBalanceText,
      );
      await HomeWidget.saveWidgetData<String>(
        keyActiveSources,
        snapshot.activeSourcesText,
      );
      await HomeWidget.saveWidgetData<String>(
        keyStreakCount,
        snapshot.streakCountText,
      );
      await HomeWidget.saveWidgetData<String>(
        keyStreakStatus,
        snapshot.streakStatusText,
      );
      await HomeWidget.saveWidgetData<String>(
        keyUpdatedAt,
        snapshot.updatedAtText,
      );
      await HomeWidget.saveWidgetData<String>(
        keyIncomeText,
        snapshot.incomeText,
      );
      await HomeWidget.saveWidgetData<String>(
        keyExpenseText,
        snapshot.expenseText,
      );

      await HomeWidget.updateWidget(
        androidName: androidProviderName,
      );
    } catch (_) {
      // Aman diabaikan saat dijalankan di unit test tanpa channel native Android
    }
  }
}
