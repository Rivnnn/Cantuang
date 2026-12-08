import 'package:catat_uang/domain/entities/daily_transaction_group.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';

class HistoryGrouper {
  const HistoryGrouper();

  /// Mengelompokkan daftar transaksi aktif per hari (YYYY-MM-DD)
  /// dan menghitung subtotal pemasukan serta pengeluaran harian dalam int Rupiah.
  ///
  /// Sesuai Aturan Bisnis #3 PRD:
  /// - Transaksi `transfer` (dan `adjustment`) ditampilkan di daftar harian,
  ///   tetapi TIDAK dihitung ke dalam total pemasukan maupun pengeluaran.
  /// - Transaksi dengan `deletedAt != null` diabaikan.
  List<DailyTransactionGroup> groupByDay(List<TransactionEntity> transactions) {
    final Map<DateTime, List<TransactionEntity>> groupedMap = {};

    for (final tx in transactions) {
      if (tx.isDeleted) continue;
      final dayKey = DateTime(tx.date.year, tx.date.month, tx.date.day);
      groupedMap.putIfAbsent(dayKey, () => <TransactionEntity>[]).add(tx);
    }

    final sortedDays = groupedMap.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    return sortedDays.map((day) {
      final dayTxs = groupedMap[day]!;
      int income = 0;
      int expense = 0;

      for (final tx in dayTxs) {
        if (tx.kind == TransactionKind.income) {
          income += tx.amount;
        } else if (tx.kind == TransactionKind.expense) {
          expense += tx.amount;
        }
      }

      return DailyTransactionGroup(
        date: day,
        transactions: dayTxs,
        totalIncome: income,
        totalExpense: expense,
      );
    }).toList();
  }
}