import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/balance_calculator.dart';
import 'package:catat_uang/domain/services/reconciliation_service.dart';

void main() {
  const reconciliationService = ReconciliationService();
  const balanceCalculator = BalanceCalculator();

  const tunai = FundingSourceEntity(
    id: 1,
    name: 'Dompet Tunai',
    type: 'tunai',
    mode: 'detail',
    initialBalance: 500000,
    isActive: true,
  );

  group('ReconciliationService - Rekonsiliasi Saldo & Kategori Tidak Tercatat',
          () {
        test(
            'Selisih negatif membuat transaksi adjustment kurang dan menyamakan saldo tercatat dengan saldo nyata',
                () {
              final plan = reconciliationService.prepareReconciliation(
                source: tunai,
                recordedBalance: 500000,
                actualBalance: 465000,
                unrecordedCategoryId: 9,
                date: DateTime(2026, 11, 25),
              );

              expect(plan.hasDifference, isTrue);
              expect(plan.difference, -35000);
              expect(plan.isPositiveAdjustment, isFalse);

              final adj = plan.adjustmentTransaction!;
              expect(adj.kind, TransactionKind.adjustment);
              expect(adj.amount, 35000);
              expect(adj.categoryId, 9);
              expect(
                adj.note,
                startsWith(TransactionEntity.negativeAdjustmentPrefix),
              );

              final saldoSetelah = balanceCalculator.saldoSumberDana(
                sourceId: tunai.id,
                sources: [tunai],
                transactions: [adj],
              );
              expect(saldoSetelah, 465000);
            });

        test(
            'Selisih positif membuat transaksi adjustment tambah dan menyamakan saldo tercatat dengan saldo nyata',
                () {
              final plan = reconciliationService.prepareReconciliation(
                source: tunai,
                recordedBalance: 500000,
                actualBalance: 550000,
                unrecordedCategoryId: 9,
                date: DateTime(2026, 11, 25),
              );

              expect(plan.hasDifference, isTrue);
              expect(plan.difference, 50000);
              expect(plan.isPositiveAdjustment, isTrue);

              final adj = plan.adjustmentTransaction!;
              expect(adj.kind, TransactionKind.adjustment);
              expect(adj.amount, 50000);
              expect(
                adj.note,
                startsWith(TransactionEntity.positiveAdjustmentPrefix),
              );

              final saldoSetelah = balanceCalculator.saldoSumberDana(
                sourceId: tunai.id,
                sources: [tunai],
                transactions: [adj],
              );
              expect(saldoSetelah, 550000);
            });

        test('Selisih nol tidak menghasilkan transaksi penyesuaian', () {
          final plan = reconciliationService.prepareReconciliation(
            source: tunai,
            recordedBalance: 500000,
            actualBalance: 500000,
            unrecordedCategoryId: 9,
            date: DateTime(2026, 11, 25),
          );

          expect(plan.hasDifference, isFalse);
          expect(plan.difference, 0);
          expect(plan.adjustmentTransaction, isNull);
        });
      });

  group('Laporan Bulanan SQL GROUP BY - TransactionDao', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test(
        'Mengagregasi pemasukan dan pengeluaran per kategori dengan GROUP BY tanpa menghitung transfer atau transaksi terhapus',
            () async {
          final bcaId = await db.fundingSourceDao.insertSource(
            FundingSourcesCompanion.insert(
              name: 'Bank BCA',
              type: 'bank',
              mode: 'detail',
              initialBalance: const Value(5000000),
            ),
          );
          final gopayId = await db.fundingSourceDao.insertSource(
            FundingSourcesCompanion.insert(
              name: 'GoPay',
              type: 'ewallet',
              mode: 'detail',
            ),
          );

          final categories = await db.categoryDao.getAllCategories();
          final makanId =
              categories.firstWhere((c) => c.name == 'Makan & Minum').id;
          final transportId =
              categories.firstWhere((c) => c.name == 'Transportasi').id;
          final gajiId = categories.firstWhere((c) => c.name == 'Gaji').id;

          final nov2026 = DateTime(2026, 11, 10);

          // Pemasukan Gaji Rp6.000.000
          await db.transactionDao.insertTransaction(
            TransactionsCompanion.insert(
              date: nov2026,
              amount: 6000000,
              kind: 'income',
              sourceId: bcaId,
              categoryId: Value(gajiId),
            ),
          );

          // 2 pengeluaran Makan & Minum (total Rp120.000)
          await db.transactionDao.insertTransaction(
            TransactionsCompanion.insert(
              date: nov2026,
              amount: 70000,
              kind: 'expense',
              sourceId: bcaId,
              categoryId: Value(makanId),
            ),
          );
          await db.transactionDao.insertTransaction(
            TransactionsCompanion.insert(
              date: nov2026,
              amount: 50000,
              kind: 'expense',
              sourceId: gopayId,
              categoryId: Value(makanId),
            ),
          );

          // 1 pengeluaran Transportasi (Rp200.000)
          await db.transactionDao.insertTransaction(
            TransactionsCompanion.insert(
              date: nov2026,
              amount: 200000,
              kind: 'expense',
              sourceId: gopayId,
              categoryId: Value(transportId),
            ),
          );

          // Transfer Rp1.000.000 (tidak boleh masuk pengeluaran/pemasukan)
          await db.transactionDao.insertTransaction(
            TransactionsCompanion.insert(
              date: nov2026,
              amount: 1000000,
              kind: 'transfer',
              sourceId: bcaId,
              targetSourceId: Value(gopayId),
            ),
          );

          // Transaksi terhapus (soft delete) tidak boleh ikut terhitung
          final deletedId = await db.transactionDao.insertTransaction(
            TransactionsCompanion.insert(
              date: nov2026,
              amount: 999000,
              kind: 'expense',
              sourceId: bcaId,
              categoryId: Value(makanId),
            ),
          );
          await db.transactionDao.softDeleteTransaction(deletedId);

          final summary =
          await db.transactionDao.getMonthlyCashflowSummary(nov2026);
          expect(summary.totalIncome, 6000000);
          expect(summary.totalExpense, 320000);
          expect(summary.netCashflow, 5680000);

          final byCategory =
          await db.transactionDao.getMonthlyExpenseByCategory(nov2026);
          expect(byCategory.length, 2);
          // Urut terbesar ke terkecil: Transportasi (200.000) lalu Makan & Minum (120.000)
          expect(byCategory[0].categoryName, 'Transportasi');
          expect(byCategory[0].totalAmount, 200000);
          expect(byCategory[1].categoryName, 'Makan & Minum');
          expect(byCategory[1].totalAmount, 120000);
          expect(byCategory[1].transactionCount, 2);
        });
  });
}