import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/history_grouper.dart';

void main() {
  const grouper = HistoryGrouper();

  group('HistoryGrouper - Pengelompokan Harian & Subtotal', () {
    test('Mengelompokkan transaksi per hari dan menghitung subtotal int dengan benar',
            () {
          final transactions = [
            TransactionEntity(
              id: 1,
              date: DateTime(2026, 11, 25, 8, 30),
              amount: 25000,
              kind: TransactionKind.expense,
              sourceId: 1,
            ),
            TransactionEntity(
              id: 2,
              date: DateTime(2026, 11, 25, 19, 15),
              amount: 150000,
              kind: TransactionKind.expense,
              sourceId: 1,
            ),
            TransactionEntity(
              id: 3,
              date: DateTime(2026, 11, 25, 20, 0),
              amount: 1000000,
              kind: TransactionKind.income,
              sourceId: 1,
            ),
            // Transfer tidak boleh dihitung ke pemasukan maupun pengeluaran
            TransactionEntity(
              id: 4,
              date: DateTime(2026, 11, 25, 21, 0),
              amount: 500000,
              kind: TransactionKind.transfer,
              sourceId: 1,
              targetSourceId: 2,
            ),
            // Hari berbeda
            TransactionEntity(
              id: 5,
              date: DateTime(2026, 11, 24, 12, 0),
              amount: 40000,
              kind: TransactionKind.expense,
              sourceId: 1,
            ),
          ];

          final groups = grouper.groupByDay(transactions);

          expect(groups.length, 2);

          // Grup pertama harus tanggal terbaru (25 Nov 2026)
          expect(groups[0].date, DateTime(2026, 11, 25));
          expect(groups[0].transactions.length, 4);
          expect(groups[0].totalIncome, 1000000);
          expect(groups[0].totalExpense, 175000);
          expect(groups[0].netTotal, 825000);

          // Grup kedua (24 Nov 2026)
          expect(groups[1].date, DateTime(2026, 11, 24));
          expect(groups[1].totalIncome, 0);
          expect(groups[1].totalExpense, 40000);
        });

    test('Mengabaikan transaksi yang sudah di-soft delete', () {
      final transactions = [
        TransactionEntity(
          id: 1,
          date: DateTime(2026, 11, 25),
          amount: 100000,
          kind: TransactionKind.expense,
          sourceId: 1,
          deletedAt: DateTime(2026, 11, 25, 15, 0),
        ),
      ];

      final groups = grouper.groupByDay(transactions);
      expect(groups, isEmpty);
    });
  });
}