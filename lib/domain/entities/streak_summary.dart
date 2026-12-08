class StreakSummary {
  final int currentStreak;
  final int longestStreak;
  final bool recordedToday;
  final bool isGraceDayUsedToday;
  final int graceDaysUsedInCurrentStreak;
  final int totalActiveDays;
  final DateTime? lastRecordedDate;

  const StreakSummary({
    required this.currentStreak,
    required this.longestStreak,
    required this.recordedToday,
    required this.isGraceDayUsedToday,
    required this.graceDaysUsedInCurrentStreak,
    required this.totalActiveDays,
    this.lastRecordedDate,
  });

  const StreakSummary.empty()
      : currentStreak = 0,
        longestStreak = 0,
        recordedToday = false,
        isGraceDayUsedToday = false,
        graceDaysUsedInCurrentStreak = 0,
        totalActiveDays = 0,
        lastRecordedDate = null;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StreakSummary &&
        other.currentStreak == currentStreak &&
        other.longestStreak == longestStreak &&
        other.recordedToday == recordedToday &&
        other.isGraceDayUsedToday == isGraceDayUsedToday &&
        other.graceDaysUsedInCurrentStreak == graceDaysUsedInCurrentStreak &&
        other.totalActiveDays == totalActiveDays &&
        other.lastRecordedDate == lastRecordedDate;
  }

  @override
  int get hashCode {
    return Object.hash(
      currentStreak,
      longestStreak,
      recordedToday,
      isGraceDayUsedToday,
      graceDaysUsedInCurrentStreak,
      totalActiveDays,
      lastRecordedDate,
    );
  }
}