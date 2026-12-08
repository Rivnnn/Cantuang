import 'package:catat_uang/domain/entities/transaction_entity.dart';

class DailyTransactionGroup {
  final DateTime date; // Dinormalisasi ke tahun, bulan, tanggal (00:00:00)
  final List<TransactionEntity> transactions;
  final int totalIncome;
  final int totalExpense;

  const DailyTransactionGroup({
    required this.date,
    required this.transactions,
    required this.totalIncome,
    required this.totalExpense,
  });

  int get netTotal => totalIncome - totalExpense;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DailyTransactionGroup) return false;
    if (other.date != date ||
        other.totalIncome != totalIncome ||
        other.totalExpense != totalExpense ||
        other.transactions.length != transactions.length) {
      return false;
    }
    for (int i = 0; i < transactions.length; i++) {
      if (other.transactions[i] != transactions[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    date,
    Object.hashAll(transactions),
    totalIncome,
    totalExpense,
  );
}