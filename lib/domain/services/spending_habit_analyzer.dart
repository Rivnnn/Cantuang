import 'package:catat_uang/domain/entities/spending_habit_analysis.dart';

class ExpenseHabitEntry {
  final DateTime date;
  final int amount;

  const ExpenseHabitEntry({
    required this.date,
    required this.amount,
  });
}

class SpendingHabitAnalyzer {
  const SpendingHabitAnalyzer();

  static const List<({int weekday, String shortName, String fullName})>
  _weekdays = [
    (weekday: 1, shortName: 'Sen', fullName: 'Senin'),
    (weekday: 2, shortName: 'Sel', fullName: 'Selasa'),
    (weekday: 3, shortName: 'Rab', fullName: 'Rabu'),
    (weekday: 4, shortName: 'Kam', fullName: 'Kamis'),
    (weekday: 5, shortName: 'Jum', fullName: 'Jumat'),
    (weekday: 6, shortName: 'Sab', fullName: 'Sabtu'),
    (weekday: 7, shortName: 'Min', fullName: 'Minggu'),
  ];

  /// Menganalisis daftar transaksi pengeluaran pada [month] dan menghitung
  /// rata-rata harian, hari dengan pengeluaran tertinggi, serta rekap mingguan.
  SpendingHabitAnalysis analyze({
    required DateTime month,
    required List<ExpenseHabitEntry> expenses,
    DateTime? referenceDate,
  }) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final refNow = referenceDate ?? DateTime.now();

    final int divisorDays;
    if (month.year == refNow.year && month.month == refNow.month) {
      divisorDays = refNow.day.clamp(1, daysInMonth);
    } else if (DateTime(month.year, month.month, 1).isAfter(
      DateTime(refNow.year, refNow.month, 1),
    )) {
      divisorDays = daysInMonth;
    } else {
      divisorDays = daysInMonth;
    }

    final validExpenses = expenses
        .where(
          (e) =>
      e.amount > 0 &&
          e.date.year == month.year &&
          e.date.month == month.month,
    )
        .toList(growable: false);

    if (validExpenses.isEmpty) {
      return SpendingHabitAnalysis.empty(elapsedOrTotalDays: divisorDays);
    }

    int totalExpense = 0;
    final activeDaysSet = <int>{};
    final dayTotals = <int, int>{for (final d in _weekdays) d.weekday: 0};
    final dayCounts = <int, int>{for (final d in _weekdays) d.weekday: 0};

    final weekTotals = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    final weekCounts = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};

    for (final entry in validExpenses) {
      totalExpense += entry.amount;
      activeDaysSet.add(entry.date.day);

      final wd = entry.date.weekday;
      dayTotals[wd] = (dayTotals[wd] ?? 0) + entry.amount;
      dayCounts[wd] = (dayCounts[wd] ?? 0) + 1;

      final weekNum = ((entry.date.day - 1) ~/ 7) + 1;
      weekTotals[weekNum] = (weekTotals[weekNum] ?? 0) + entry.amount;
      weekCounts[weekNum] = (weekCounts[weekNum] ?? 0) + 1;
    }

    final averageDaily = (totalExpense / divisorDays).round();

    final byDay = _weekdays
        .map(
          (d) => DayOfWeekSpendingItem(
        weekday: d.weekday,
        shortName: d.shortName,
        fullName: d.fullName,
        totalExpense: dayTotals[d.weekday] ?? 0,
        transactionCount: dayCounts[d.weekday] ?? 0,
      ),
    )
        .toList(growable: false);

    DayOfWeekSpendingItem? peakDay;
    for (final item in byDay) {
      if (item.totalExpense <= 0) continue;
      if (peakDay == null || item.totalExpense > peakDay.totalExpense) {
        peakDay = item;
      }
    }

    final maxWeekIndex = daysInMonth > 28 ? 5 : 4;
    final buckets = <WeeklySpendingBucket>[];
    for (int w = 1; w <= maxWeekIndex; w++) {
      final startDay = ((w - 1) * 7) + 1;
      final endDay = (w * 7) < daysInMonth ? (w * 7) : daysInMonth;
      buckets.add(
        WeeklySpendingBucket(
          weekIndex: w,
          label: 'Minggu $w',
          dateRangeLabel: '$startDay–$endDay',
          totalExpense: weekTotals[w] ?? 0,
          transactionCount: weekCounts[w] ?? 0,
        ),
      );
    }

    return SpendingHabitAnalysis(
      totalExpense: totalExpense,
      totalTransactions: validExpenses.length,
      elapsedOrTotalDays: divisorDays,
      activeSpendingDays: activeDaysSet.length,
      averageDailyExpense: averageDaily,
      peakSpendingDay: peakDay,
      weeklyBuckets: buckets,
      byDayOfWeek: byDay,
    );
  }
}