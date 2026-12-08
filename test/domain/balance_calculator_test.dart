import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/domain/entities/balance_snapshot_entity.dart';
import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/balance_calculator.dart';

void main() {
  const calculator = BalanceCalculator();

  group('BalanceCalculator - Perhitungan Saldo Sumber Dana & Total Uang', () {
    test('Kasus 1: Saldo awal tanpa transaksi mengembalikan initialBalance', () {
      const sources = [
        FundingSourceEntity(
          id: 1,
          name: 'Tunai Dompet',
          type: 'tunai',
          mode: 'detail',
          initialBalance: 1000000,
        ),
      ];

      final saldo = calculator.saldoSumberDana(
        sourceId: 1,
        sources: sources,
        transactions: const [],
      );

      expect(saldo, 1000000);
      expect(
        calculator.totalUang(sources: sources, transactions: const []),
        1000000,
      );
    });

    test('Kasus 2: Pemasukan dan pengeluaran biasa dihitung akurat', () {
      const sources = [
        FundingSourceEntity(
          id: 1,
          name: 'Bank BCA',
          type: 'bank',
          mode: 'detail',
          initialBalance: 500000,
        ),
      ];

      final transactions = [
        TransactionEntity(
          id: 1,
          date: DateTime(2026, 11, 20),
          amount: 2000000,
          kind: TransactionKind.income,
          sourceId: 1,
        ),
        TransactionEntity(
          id: 2,
          date: DateTime(2026, 11, 21),
          amount: 350000,
          kind: TransactionKind.expense,
          sourceId: 1,
        ),
        TransactionEntity(
          id: 3,
          date: DateTime(2026, 11, 22),
          amount: 150000,
          kind: TransactionKind.expense,
          sourceId: 1,
        ),
      ];

      final saldo = calculator.saldoSumberDana(
        sourceId: 1,
        sources: sources,
        transactions: transactions,
      );

      // 500.000 + 2.000.000 - 350.000 - 150.000 = 2.000.000
      expect(saldo, 2000000);
    });

    test('Kasus 3: Transfer antar sumber dana tidak mengubah total uang', () {
      const sources = [
        FundingSourceEntity(
          id: 1,
          name: 'Bank BCA',
          type: 'bank',
          mode: 'detail',
          initialBalance: 5000000,
        ),
        FundingSourceEntity(
          id: 2,
          name: 'GoPay',
          type: 'ewallet',
          mode: 'detail',
          initialBalance: 200000,
        ),
      ];

      final transactions = [
        TransactionEntity(
          id: 1,
          date: DateTime(2026, 11, 25),
          amount: 1000000,
          kind: TransactionKind.transfer,
          sourceId: 1,
          targetSourceId: 2,
        ),
      ];

      final saldoBca = calculator.saldoSumberDana(
        sourceId: 1,
        sources: sources,
        transactions: transactions,
      );
      final saldoGopay = calculator.saldoSumberDana(
        sourceId: 2,
        sources: sources,
        transactions: transactions,
      );
      final total = calculator.totalUang(
        sources: sources,
        transactions: transactions,
      );

      expect(saldoBca, 4000000);
      expect(saldoGopay, 1200000);
      expect(total, 5200000);
    });

    test('Kasus 4: Transfer dengan biaya admin terpisah mengurangi total uang sebesar biaya admin',
            () {
          const sources = [
            FundingSourceEntity(
              id: 1,
              name: 'Bank Mandiri',
              type: 'bank',
              mode: 'detail',
              initialBalance: 3000000,
            ),
            FundingSourceEntity(
              id: 2,
              name: 'DANA',
              type: 'ewallet',
              mode: 'detail',
              initialBalance: 100000,
            ),
          ];

          final transactions = [
            TransactionEntity(
              id: 1,
              date: DateTime(2026, 11, 25),
              amount: 500000,
              kind: TransactionKind.transfer,
              sourceId: 1,
              targetSourceId: 2,
            ),
            TransactionEntity(
              id: 2,
              date: DateTime(2026, 11, 25),
              amount: 6500,
              kind: TransactionKind.expense,
              sourceId: 1,
              note: 'Biaya admin transfer',
            ),
          ];

          expect(
            calculator.saldoSumberDana(
              sourceId: 1,
              sources: sources,
              transactions: transactions,
            ),
            2493500,
          );
          expect(
            calculator.saldoSumberDana(
              sourceId: 2,
              sources: sources,
              transactions: transactions,
            ),
            600000,
          );
          expect(
            calculator.totalUang(sources: sources, transactions: transactions),
            3093500, // 3.100.000 - 6.500
          );
        });

    test('Kasus 5: Menghapus (soft delete) dan memulihkan transaksi mengembalikan saldo',
            () {
          const sources = [
            FundingSourceEntity(
              id: 1,
              name: 'Tunai',
              type: 'tunai',
              mode: 'detail',
              initialBalance: 1000000,
            ),
          ];

          final activeExpense = TransactionEntity(
            id: 1,
            date: DateTime(2026, 11, 25),
            amount: 250000,
            kind: TransactionKind.expense,
            sourceId: 1,
          );

          // Sebelum dihapus
          expect(
            calculator.saldoSumberDana(
              sourceId: 1,
              sources: sources,
              transactions: [activeExpense],
            ),
            750000,
          );

          // Setelah soft delete
          final softDeletedExpense = activeExpense.copyWith(
            deletedAt: DateTime(2026, 11, 25, 14, 0),
          );
          expect(
            calculator.saldoSumberDana(
              sourceId: 1,
              sources: sources,
              transactions: [softDeletedExpense],
            ),
            1000000,
          );

          // Setelah dipulihkan (urungkan)
          final restoredExpense = softDeletedExpense.copyWith(clearDeletedAt: true);
          expect(
            calculator.saldoSumberDana(
              sourceId: 1,
              sources: sources,
              transactions: [restoredExpense],
            ),
            750000,
          );
        });

    test('Kasus 6: Mengedit nominal transaksi mengubah saldo dengan benar', () {
      const sources = [
        FundingSourceEntity(
          id: 1,
          name: 'ShopeePay',
          type: 'ewallet',
          mode: 'detail',
          initialBalance: 500000,
        ),
      ];

      final originalTx = TransactionEntity(
        id: 1,
        date: DateTime(2026, 11, 25),
        amount: 100000,
        kind: TransactionKind.expense,
        sourceId: 1,
      );

      expect(
        calculator.saldoSumberDana(
          sourceId: 1,
          sources: sources,
          transactions: [originalTx],
        ),
        400000,
      );

      final editedTx = originalTx.copyWith(amount: 175000);

      expect(
        calculator.saldoSumberDana(
          sourceId: 1,
          sources: sources,
          transactions: [editedTx],
        ),
        325000,
      );
    });

    test('Kasus 7: Transaksi penyesuaian rekonsiliasi (plus dan minus) dengan amount positif',
            () {
          const sources = [
            FundingSourceEntity(
              id: 1,
              name: 'Tunai',
              type: 'tunai',
              mode: 'detail',
              initialBalance: 1000000,
            ),
          ];

          // Penyesuaian +50.000
          final surplusAdjustment = TransactionEntity(
            id: 1,
            date: DateTime(2026, 11, 25),
            amount: 50000,
            kind: TransactionKind.adjustment,
            sourceId: 1,
            note: TransactionEntity.formatAdjustmentNote(isPositive: true),
          );

          expect(
            calculator.saldoSumberDana(
              sourceId: 1,
              sources: sources,
              transactions: [surplusAdjustment],
            ),
            1050000,
          );

          // Penyesuaian -30.000 (amount tetap positif 30.000)
          final deficitAdjustment = TransactionEntity(
            id: 2,
            date: DateTime(2026, 11, 26),
            amount: 30000,
            kind: TransactionKind.adjustment,
            sourceId: 1,
            note: TransactionEntity.formatAdjustmentNote(isPositive: false),
          );

          expect(
            calculator.saldoSumberDana(
              sourceId: 1,
              sources: sources,
              transactions: [surplusAdjustment, deficitAdjustment],
            ),
            1020000,
          );
        });

    test('Kasus 8: Sumber dana nonaktif tidak dihitung dalam totalUang()', () {
      const sources = [
        FundingSourceEntity(
          id: 1,
          name: 'Bank Aktif',
          type: 'bank',
          mode: 'detail',
          initialBalance: 2000000,
          isActive: true,
        ),
        FundingSourceEntity(
          id: 2,
          name: 'Rekening Lama Nonaktif',
          type: 'bank',
          mode: 'detail',
          initialBalance: 1500000,
          isActive: false,
        ),
      ];

      expect(
        calculator.saldoSumberDana(
          sourceId: 2,
          sources: sources,
          transactions: const [],
        ),
        1500000,
      );
      expect(
        calculator.totalUang(sources: sources, transactions: const []),
        2000000,
      );
    });

    test('Kasus 9: Sumber dana mode pantau mengambil snapshot terbaru', () {
      const sources = [
        FundingSourceEntity(
          id: 1,
          name: 'Reksa Dana / Tabungan Pantau',
          type: 'lainnya',
          mode: 'pantau',
          initialBalance: 5000000,
        ),
      ];

      // Jika belum ada snapshot, pakai initialBalance
      expect(
        calculator.saldoSumberDana(
          sourceId: 1,
          sources: sources,
          transactions: const [],
          snapshots: const [],
        ),
        5000000,
      );

      // Jika ada snapshot, pakai tanggal terbaru
      final snapshots = [
        BalanceSnapshotEntity(
          id: 1,
          sourceId: 1,
          date: DateTime(2026, 10, 1),
          balance: 5250000,
        ),
        BalanceSnapshotEntity(
          id: 2,
          sourceId: 1,
          date: DateTime(2026, 11, 1),
          balance: 5750000,
        ),
      ];

      expect(
        calculator.saldoSumberDana(
          sourceId: 1,
          sources: sources,
          transactions: const [],
          snapshots: snapshots,
        ),
        5750000,
      );
    });

    test('Kasus 10: Nominal besar di atas 2 miliar tidak mengalami integer overflow', () {
      const sources = [
        FundingSourceEntity(
          id: 1,
          name: 'Rekening Utama',
          type: 'bank',
          mode: 'detail',
          initialBalance: 2500000000, // Rp2,5 Miliar
        ),
      ];

      final transactions = [
        TransactionEntity(
          id: 1,
          date: DateTime(2026, 11, 25),
          amount: 3500000000, // Rp3,5 Miliar
          kind: TransactionKind.income,
          sourceId: 1,
        ),
        TransactionEntity(
          id: 2,
          date: DateTime(2026, 11, 26),
          amount: 500000000, // Rp500 Juta
          kind: TransactionKind.expense,
          sourceId: 1,
        ),
      ];

      final saldo = calculator.saldoSumberDana(
        sourceId: 1,
        sources: sources,
        transactions: transactions,
      );

      // 2.500.000.000 + 3.500.000.000 - 500.000.000 = 5.500.000.000 (Rp5,5 Miliar)
      expect(saldo, 5500000000);
      expect(
        calculator.totalUang(sources: sources, transactions: transactions),
        5500000000,
      );
    });
  });
}