class WeeklySpendingBucket {
  final int weekIndex; // 1..5
  final String label; // "Minggu 1", "Minggu 2", dst.
  final String dateRangeLabel; // "1–7", "8–14", dst.
  final int totalExpense;
  final int transactionCount;

  const WeeklySpendingBucket({
    required this.weekIndex,
    required this.label,
    required this.dateRangeLabel,
    required this.totalExpense,
    required this.transactionCount,
  });
}

class DayOfWeekSpendingItem {
  final int weekday; // 1 = Senin .. 7 = Minggu
  final String shortName; // "Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"
  final String fullName; // "Senin" .. "Minggu"
  final int totalExpense;
  final int transactionCount;

  const DayOfWeekSpendingItem({
    required this.weekday,
    required this.shortName,
    required this.fullName,
    required this.totalExpense,
    required this.transactionCount,
  });
}

class SpendingHabitAnalysis {
  final int totalExpense;
  final int totalTransactions;
  final int elapsedOrTotalDays;
  final int activeSpendingDays;
  final int averageDailyExpense;
  final DayOfWeekSpendingItem? peakSpendingDay;
  final List<WeeklySpendingBucket> weeklyBuckets;
  final List<DayOfWeekSpendingItem> byDayOfWeek;

  const SpendingHabitAnalysis({
    required this.totalExpense,
    required this.totalTransactions,
    required this.elapsedOrTotalDays,
    required this.activeSpendingDays,
    required this.averageDailyExpense,
    required this.peakSpendingDay,
    required this.weeklyBuckets,
    required this.byDayOfWeek,
  });

  const SpendingHabitAnalysis.empty({
    this.elapsedOrTotalDays = 30,
  })  : totalExpense = 0,
        totalTransactions = 0,
        activeSpendingDays = 0,
        averageDailyExpense = 0,
        peakSpendingDay = null,
        weeklyBuckets = const [],
        byDayOfWeek = const [];

  int weeklySharePercent(int weekExpense) {
    if (totalExpense <= 0) return 0;
    return ((weekExpense * 100) / totalExpense).round();
  }
}