import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/domain/services/spending_habit_analyzer.dart';

void main() {
  const analyzer = SpendingHabitAnalyzer();

  group('SpendingHabitAnalyzer.analyze', () {
    test('Menghitung rata-rata harian, hari paling boros, dan rekap mingguan',
            () {
          // November 2026: 1 Nov 2026 = Minggu, 20 Nov 2026 = Jumat, 22 Nov 2026 = Minggu
          final expenses = [
            ExpenseHabitEntry(date: DateTime(2026, 11, 1), amount: 200000), // Minggu 1, Minggu
            ExpenseHabitEntry(date: DateTime(2026, 11, 10), amount: 300000), // Minggu 2, Selasa
            ExpenseHabitEntry(date: DateTime(2026, 11, 20), amount: 450000), // Minggu 3, Jumat
            ExpenseHabitEntry(date: DateTime(2026, 11, 22), amount: 250000), // Minggu 4, Minggu
          ];

          final analysis = analyzer.analyze(
            month: DateTime(2026, 11, 1),
            expenses: expenses,
            referenceDate: DateTime(2026, 11, 25), // 25 hari berjalan
          );

          expect(analysis.totalExpense, 1200000);
          expect(analysis.totalTransactions, 4);
          expect(analysis.elapsedOrTotalDays, 25);
          expect(analysis.activeSpendingDays, 4);
          expect(analysis.averageDailyExpense, 48000); // 1.200.000 / 25

          // Total hari Minggu: 200.000 + 250.000 = 450.000; Jumat: 450.000
          expect(analysis.peakSpendingDay, isNotNull);
          expect(analysis.peakSpendingDay!.totalExpense, 450000);

          // November memiliki 30 hari -> 5 bucket pekan
          expect(analysis.weeklyBuckets.length, 5);
          expect(analysis.weeklyBuckets[0].totalExpense, 200000); // Tgl 1–7
          expect(analysis.weeklyBuckets[1].totalExpense, 300000); // Tgl 8–14
          expect(analysis.weeklyBuckets[2].totalExpense, 450000); // Tgl 15–21
          expect(analysis.weeklyBuckets[3].totalExpense, 250000); // Tgl 22–28
          expect(analysis.weeklyBuckets[4].dateRangeLabel, '29–30');
        });

    test('Mengembalikan analisis kosong bersih saat tidak ada pengeluaran pada bulan terpilih',
            () {
          final empty = analyzer.analyze(
            month: DateTime(2026, 10, 1),
            expenses: const [],
            referenceDate: DateTime(2026, 11, 25),
          );

          expect(empty.totalExpense, 0);
          expect(empty.averageDailyExpense, 0);
          expect(empty.peakSpendingDay, isNull);
          expect(empty.weeklyBuckets, isEmpty);
          expect(empty.elapsedOrTotalDays, 31); // Oktober punya 31 hari
        });
  });
}