import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/database/daos/transaction_dao.dart';
import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/reconciliation_service.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';
import 'package:catat_uang/presentation/providers/funding_source_provider.dart';

class MonthlyReportData {
  final DateTime month;
  final MonthlyCashflowSummary currentSummary;
  final MonthlyCashflowSummary previousSummary;
  final List<CategoryExpenseRow> expenseByCategory;
  final List<MonthlyTrendRow> sixMonthTrend;

  const MonthlyReportData({
    required this.month,
    required this.currentSummary,
    required this.previousSummary,
    required this.expenseByCategory,
    required this.sixMonthTrend,
  });

  int get expenseDiffFromPrevious =>
      currentSummary.totalExpense - previousSummary.totalExpense;

  /// Persentase perubahan pengeluaran dibanding bulan lalu (integer bulat).
  /// Mengembalikan null jika bulan lalu Rp0.
  int? get expenseChangePercentFromPrevious {
    final prev = previousSummary.totalExpense;
    if (prev <= 0) return null;
    final diff = currentSummary.totalExpense - prev;
    final sign = diff >= 0 ? 1 : -1;
    final absPercent = ((diff.abs() * 100) + (prev ~/ 2)) ~/ prev;
    return sign * absPercent;
  }

  /// Persentase porsi sebuah kategori terhadap total pengeluaran bulan ini (int).
  int categorySharePercent(int categoryAmount) {
    final total = currentSummary.totalExpense;
    if (total <= 0 || categoryAmount <= 0) return 0;
    return ((categoryAmount * 100) + (total ~/ 2)) ~/ total;
  }
}

final selectedReportMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, 1);
});

final monthlyReportProvider = FutureProvider<MonthlyReportData>((ref) async {
  final month = ref.watch(selectedReportMonthProvider);
  // Dengarkan perubahan transaksi aktif agar laporan otomatis segar saat transaksi ditambah/diubah/dihapus
  ref.watch(allActiveTransactionsStreamProvider);

  final db = ref.watch(appDatabaseProvider);
  final prevMonth = DateTime(month.year, month.month - 1, 1);

  final currentSummary =
  await db.transactionDao.getMonthlyCashflowSummary(month);
  final previousSummary =
  await db.transactionDao.getMonthlyCashflowSummary(prevMonth);
  final expenseByCategory =
  await db.transactionDao.getMonthlyExpenseByCategory(month);
  final sixMonthTrend = await db.transactionDao.getMonthlyTrend(
    endMonth: month,
    monthCount: 6,
  );

  return MonthlyReportData(
    month: month,
    currentSummary: currentSummary,
    previousSummary: previousSummary,
    expenseByCategory: expenseByCategory,
    sixMonthTrend: sixMonthTrend,
  );
});

class ReconciliationActions {
  final Ref _ref;
  final ReconciliationService _service = const ReconciliationService();

  ReconciliationActions(this._ref);

  /// Menjalankan rekonsiliasi saldo untuk sumber dana:
  /// - Membandingkan saldo tercatat vs saldo nyata.
  /// - Jika ada selisih, menyimpan transaksi `adjustment` berkategori `'Tidak tercatat'`.
  /// - Mengembalikan nilai selisih (`actualBalance - recordedBalance`).
  Future<int> reconcileSourceBalance({
    required FundingSource source,
    required int recordedBalance,
    required int actualBalance,
    DateTime? date,
    String? customNote,
  }) async {
    final db = _ref.read(appDatabaseProvider);

    var unrecordedCategory = await db.categoryDao.findByNameAndKind(
      'Tidak tercatat',
      'expense',
    );
    final unrecordedCategoryId = unrecordedCategory?.id ??
        await db.categoryDao.insertCategory(
          CategoriesCompanion.insert(
            name: 'Tidak tercatat',
            kind: 'expense',
            icon: 'help_outline',
          ),
        );

    final plan = _service.prepareReconciliation(
      source: FundingSourceEntity(
        id: source.id,
        name: source.name,
        type: source.type,
        mode: source.mode,
        initialBalance: source.initialBalance,
        isActive: source.isActive,
      ),
      recordedBalance: recordedBalance,
      actualBalance: actualBalance,
      unrecordedCategoryId: unrecordedCategoryId,
      date: date ?? DateTime.now(),
      customNote: customNote,
    );

    if (plan.adjustmentTransaction != null) {
      final adj = plan.adjustmentTransaction!;
      await db.transactionDao.saveTransactionWithCategoryUsage(
        entry: TransactionsCompanion.insert(
          date: adj.date,
          amount: adj.amount,
          kind: TransactionKind.adjustment.toDbString(),
          sourceId: adj.sourceId,
          categoryId: Value(adj.categoryId),
          note: Value(adj.note),
        ),
        categoryIdToIncrement: unrecordedCategoryId,
      );
    }

    return plan.difference;
  }
}

final reconciliationActionsProvider = Provider<ReconciliationActions>((ref) {
  return ReconciliationActions(ref);
});