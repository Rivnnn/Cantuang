import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/domain/entities/home_widget_snapshot.dart';
import 'package:catat_uang/domain/entities/streak_summary.dart';

void main() {
  group('HomeWidgetSnapshot.fromData', () {
    test('Memformat total saldo normal, jumlah sumber dana, dan status streak tercatat hari ini',
            () {
          final snapshot = HomeWidgetSnapshot.fromData(
            totalMoney: 12750000,
            activeSourcesCount: 3,
            streak: const StreakSummary(
              currentStreak: 7,
              longestStreak: 12,
              recordedToday: true,
              isGraceDayUsedToday: false,
              graceDaysUsedInCurrentStreak: 0,
              totalActiveDays: 20,
            ),
            maskBalance: false,
            updatedAt: DateTime(2026, 11, 25, 18, 5),
          );

          expect(snapshot.totalBalanceText, 'Rp12.750.000');
          expect(snapshot.activeSourcesText, '3 sumber dana aktif');
          expect(snapshot.streakCountText, '7 Hari');
          expect(snapshot.streakStatusText, 'Sudah tercatat hari ini');
          expect(snapshot.updatedAtText, 'Diperbarui 18:05');
          expect(snapshot.isBalanceMasked, isFalse);
        });

    test('Menyamarkan saldo menjadi Rp •••••• saat opsi privasi aktif', () {
      final snapshot = HomeWidgetSnapshot.fromData(
        totalMoney: 5000000,
        activeSourcesCount: 2,
        streak: const StreakSummary(
          currentStreak: 4,
          longestStreak: 4,
          recordedToday: false,
          isGraceDayUsedToday: true,
          graceDaysUsedInCurrentStreak: 1,
          totalActiveDays: 4,
        ),
        maskBalance: true,
        updatedAt: DateTime(2026, 11, 25, 9, 30),
      );

      expect(snapshot.totalBalanceText, 'Rp ••••••');
      expect(snapshot.streakCountText, '4 Hari');
      expect(snapshot.streakStatusText, 'Jeda maaf 1 hari aktif');
      expect(snapshot.isBalanceMasked, isTrue);
    });

    test('Menampilkan ajakan pencatatan saat streak masih 0 hari', () {
      final snapshot = HomeWidgetSnapshot.fromData(
        totalMoney: 0,
        activeSourcesCount: 0,
        streak: const StreakSummary.empty(),
        maskBalance: false,
      );

      expect(snapshot.totalBalanceText, 'Rp0');
      expect(snapshot.activeSourcesText, 'Belum ada sumber dana aktif');
      expect(snapshot.streakCountText, '0 Hari');
      expect(snapshot.streakStatusText, 'Catat 1 transaksi hari ini');
    });
  });
}