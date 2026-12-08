import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/domain/entities/spending_habit_analysis.dart';
import 'package:catat_uang/domain/services/spending_habit_analyzer.dart';
import 'package:catat_uang/presentation/providers/funding_source_provider.dart';
import 'package:catat_uang/presentation/providers/reconciliation_and_report_provider.dart';

final spendingHabitAnalysisProvider =
Provider<AsyncValue<SpendingHabitAnalysis>>((ref) {
  final selectedMonth = ref.watch(selectedReportMonthProvider);
  final txAsync = ref.watch(allActiveTransactionsStreamProvider);

  return txAsync.whenData((allTxs) {
    final expenses = allTxs
        .where((tx) => tx.kind == 'expense')
        .map((tx) => ExpenseHabitEntry(date: tx.date, amount: tx.amount))
        .toList(growable: false);

    return const SpendingHabitAnalyzer().analyze(
      month: selectedMonth,
      expenses: expenses,
    );
  });
});