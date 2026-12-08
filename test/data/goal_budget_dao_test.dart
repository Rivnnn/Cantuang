import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/data/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('Membuat 4 tabel Tahap 2 (goals, goal_allocations, budget_plans, budget_allocations)',
          () async {
        final result = await db
            .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
        )
            .get();

        final tableNames = result.map((row) => row.read<String>('name')).toSet();

        expect(
          tableNames,
          containsAll(<String>[
            'goals',
            'goal_allocations',
            'budget_plans',
            'budget_allocations',
          ]),
        );
      });

  test('Alokasi tabungan virtual menaikkan dana terkumpul tujuan tanpa mengubah saldo sumber dana',
          () async {
        final sourceId = await db.fundingSourceDao.insertSource(
          FundingSourcesCompanion.insert(
            name: 'Bank BCA',
            type: 'bank',
            mode: 'detail',
            initialBalance: const Value(10000000),
          ),
        );

        final goalId = await db.goalDao.insertGoal(
          GoalsCompanion.insert(
            name: 'Dana Darurat',
            targetAmount: 12000000,
            deadline: DateTime(2027, 7, 25),
            isEmergencyFund: const Value(true),
          ),
        );

        await db.goalDao.insertGoalAllocation(
          goalId: goalId,
          amount: 1250000,
          date: DateTime(2026, 11, 25),
        );
        await db.goalDao.insertGoalAllocation(
          goalId: goalId,
          amount: 750000,
          date: DateTime(2026, 11, 26),
        );

        final goalsList = await db.goalDao.watchAllGoalsWithCollected().first;
        expect(goalsList.length, 1);
        expect(goalsList.first.collectedAmount, 2000000);
        expect(goalsList.first.isEmergencyFund, isTrue);

        // Pastikan tidak ada transaksi transfer/pengeluaran yang dibuat di tabel transactions
        final activeTxs = await db.transactionDao.getAllActiveTransactions();
        expect(activeTxs, isEmpty);

        final source = (await db.fundingSourceDao.getAllSources())
            .firstWhere((s) => s.id == sourceId);
        expect(source.initialBalance, 10000000);
      });

  test('Membuat template anggaran default 50/30/20 dan menghitung pengeluaran aktual per pos',
          () async {
        final month = DateTime(2026, 11, 1);
        final bundle = await db.budgetDao.getOrCreatePlanForMonth(month);

        expect(bundle.percentForGroup('kebutuhan'), 50);
        expect(bundle.percentForGroup('keinginan'), 30);
        expect(bundle.percentForGroup('tabungan'), 20);

        await db.budgetDao.updatePlanConfiguration(
          planId: bundle.plan.id,
          incomeReference: 5000000,
          kebutuhanPercent: 50,
          keinginanPercent: 30,
          tabunganPercent: 20,
        );

        final updated = await db.budgetDao.getOrCreatePlanForMonth(month);
        expect(updated.amountForGroup('kebutuhan'), 2500000);
        expect(updated.amountForGroup('keinginan'), 1500000);
        expect(updated.amountForGroup('tabungan'), 1000000);

        // Masukkan pengeluaran Makan & Minum Rp2.100.000 (84% dari pos Kebutuhan 2.500.000)
        final sourceId = await db.fundingSourceDao.insertSource(
          FundingSourcesCompanion.insert(
            name: 'Tunai',
            type: 'tunai',
            mode: 'detail',
          ),
        );
        final categories = await db.categoryDao.getAllCategories();
        final makanId = categories.firstWhere((c) => c.name == 'Makan & Minum').id;

        await db.transactionDao.insertTransaction(
          TransactionsCompanion.insert(
            date: DateTime(2026, 11, 15),
            amount: 2100000,
            kind: 'expense',
            sourceId: sourceId,
            categoryId: Value(makanId),
          ),
        );

        final spending = await db.budgetDao.watchMonthlyPosSpending(month).first;
        expect(spending.kebutuhanSpent, 2100000);
        expect(spending.keinginanSpent, 0);
      });
}