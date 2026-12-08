import 'package:catat_uang/domain/entities/streak_summary.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';

class StreakCalculator {
  const StreakCalculator();

  /// Normalisasi tanggal kalender ke UTC midnight agar selisih hari (`inDays`)
  /// selalu bulat dan kebal terhadap pergeseran jam/zona waktu.
  DateTime _toUtcDay(DateTime dt) => DateTime.utc(dt.year, dt.month, dt.day);

  DateTime _toLocalDay(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Menghitung streak pencatatan harian dari transaksi aktif (`deletedAt == null`)
  /// dengan aturan **1 hari jeda maaf otomatis**:
  /// - Selisih 1 hari antar tanggal catatan = beruntun normal.
  /// - Selisih 2 hari antar tanggal catatan (1 hari terlewat) = dimaafkan otomatis,
  ///   streak tetap berlanjut tanpa terputus.
  /// - Selisih >= 3 hari (2+ hari berturut-turut terlewat) = streak terputus.
  StreakSummary hitungStreak({
    required List<TransactionEntity> transactions,
    DateTime? hariIni,
  }) {
    final now = hariIni ?? DateTime.now();
    final todayUtc = _toUtcDay(now);

    final uniqueUtcDays = <DateTime>{};
    for (final tx in transactions) {
      if (tx.isDeleted) continue;
      final txUtc = _toUtcDay(tx.date);
      if (!txUtc.isAfter(todayUtc)) {
        uniqueUtcDays.add(txUtc);
      }
    }

    if (uniqueUtcDays.isEmpty) {
      return const StreakSummary.empty();
    }

    final sortedDays = uniqueUtcDays.toList()..sort();

    // 1. Hitung rekor streak terpanjang sepanjang waktu (longestStreak)
    int longestStreak = 1;
    int runningStreak = 1;
    for (int i = 1; i < sortedDays.length; i++) {
      final gap = sortedDays[i].difference(sortedDays[i - 1]).inDays;
      if (gap <= 2) {
        runningStreak++;
        if (runningStreak > longestStreak) {
          longestStreak = runningStreak;
        }
      } else {
        runningStreak = 1;
      }
    }

    // 2. Evaluasi streak aktif saat ini relatif terhadap hariIni
    final latestUtc = sortedDays.last;
    final daysSinceLast = todayUtc.difference(latestUtc).inDays;
    final recordedToday = daysSinceLast == 0;
    final lastRecordedLocal = _toLocalDay(
      DateTime(latestUtc.year, latestUtc.month, latestUtc.day),
    );

    // Jika absen 2 hari atau lebih (daysSinceLast >= 3), streak saat ini terputus
    if (daysSinceLast >= 3) {
      return StreakSummary(
        currentStreak: 0,
        longestStreak: longestStreak,
        recordedToday: false,
        isGraceDayUsedToday: false,
        graceDaysUsedInCurrentStreak: 0,
        totalActiveDays: sortedDays.length,
        lastRecordedDate: lastRecordedLocal,
      );
    }

    int currentStreak = 1;
    int graceDaysUsed = daysSinceLast == 2 ? 1 : 0;

    for (int i = sortedDays.length - 1; i >= 1; i--) {
      final gap = sortedDays[i].difference(sortedDays[i - 1]).inDays;
      if (gap <= 2) {
        currentStreak++;
        if (gap == 2) {
          graceDaysUsed++;
        }
      } else {
        break;
      }
    }

    if (currentStreak > longestStreak) {
      longestStreak = currentStreak;
    }

    return StreakSummary(
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      recordedToday: recordedToday,
      isGraceDayUsedToday: daysSinceLast == 2,
      graceDaysUsedInCurrentStreak: graceDaysUsed,
      totalActiveDays: sortedDays.length,
      lastRecordedDate: lastRecordedLocal,
    );
  }
}