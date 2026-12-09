import 'package:intl/intl.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/domain/entities/streak_summary.dart';

class HomeWidgetSnapshot {
  final String totalBalanceText;
  final String activeSourcesText;
  final String streakCountText;
  final String streakStatusText;
  final String updatedAtText;
  final String incomeText;
  final String expenseText;
  final bool isBalanceMasked;

  const HomeWidgetSnapshot({
    required this.totalBalanceText,
    required this.activeSourcesText,
    required this.streakCountText,
    required this.streakStatusText,
    required this.updatedAtText,
    required this.incomeText,
    required this.expenseText,
    required this.isBalanceMasked,
  });

  factory HomeWidgetSnapshot.fromData({
    required int totalMoney,
    required int activeSourcesCount,
    required StreakSummary streak,
    required bool maskBalance,
    int totalIncome = 0,
    int totalExpense = 0,
    DateTime? updatedAt,
  }) {
    final balanceText =
        maskBalance ? 'Rp ••••••' : RupiahFormatter.format(totalMoney);

    final sourcesText = activeSourcesCount == 0
        ? 'Belum ada sumber dana aktif'
        : '$activeSourcesCount sumber dana aktif';

    final streakCount = '${streak.currentStreak} Hari';

    final String streakStatus;
    if (streak.currentStreak == 0) {
      streakStatus = 'Catat 1 transaksi hari ini';
    } else if (streak.isGraceDayUsedToday) {
      streakStatus = 'Jeda maaf 1 hari aktif';
    } else if (streak.recordedToday) {
      streakStatus = 'Sudah tercatat hari ini';
    } else {
      streakStatus = 'Belum mencatat hari ini';
    }

    final timeStr = DateFormat('HH:mm').format(updatedAt ?? DateTime.now());

    return HomeWidgetSnapshot(
      totalBalanceText: balanceText,
      activeSourcesText: sourcesText,
      streakCountText: streakCount,
      streakStatusText: streakStatus,
      updatedAtText: 'Cantuang • $timeStr',
      incomeText: maskBalance ? '+Rp ••••••' : '+${RupiahFormatter.format(totalIncome)}',
      expenseText: maskBalance ? '-Rp ••••••' : '-${RupiahFormatter.format(totalExpense)}',
      isBalanceMasked: maskBalance,
    );
  }
}
