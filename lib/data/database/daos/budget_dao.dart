import 'package:drift/drift.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/database/tables.dart';

part 'budget_dao.g.dart';

class BudgetPlanBundle {
  final BudgetPlan plan;
  final List<BudgetAllocation> groupAllocations;

  const BudgetPlanBundle({
    required this.plan,
    required this.groupAllocations,
  });

  int percentForGroup(String groupName) {
    for (final item in groupAllocations) {
      if (item.group == groupName &&
          item.categoryId == null &&
          item.goalId == null) {
        return item.percent;
      }
    }
    switch (groupName) {
      case 'kebutuhan':
        return 50;
      case 'keinginan':
        return 30;
      case 'tabungan':
        return 20;
      default:
        return 0;
    }
  }

  int amountForGroup(String groupName) {
    for (final item in groupAllocations) {
      if (item.group == groupName &&
          item.categoryId == null &&
          item.goalId == null) {
        return item.amount;
      }
    }
    final pct = percentForGroup(groupName);
    return ((plan.incomeReference * pct) + 50) ~/ 100;
  }
}

class MonthlyPosSpending {
  final int kebutuhanSpent;
  final int keinginanSpent;

  const MonthlyPosSpending({
    required this.kebutuhanSpent,
    required this.keinginanSpent,
  });
}

@DriftAccessor(tables: [BudgetPlans, BudgetAllocations, Transactions, Categories])
class BudgetDao extends DatabaseAccessor<AppDatabase> with _$BudgetDaoMixin {
  BudgetDao(super.db);

  DateTime _normalizeMonth(DateTime date) => DateTime(date.year, date.month, 1);

  /// Mengambil rencana anggaran bulan tertentu, atau otomatis membuatkan
  /// template default 50% Kebutuhan / 30% Keinginan / 20% Tabungan jika belum ada.
  Future<BudgetPlanBundle> getOrCreatePlanForMonth(DateTime month) async {
    final normalizedMonth = _normalizeMonth(month);

    return transaction(() async {
      var plan = await (select(budgetPlans)
        ..where((p) => p.month.equals(normalizedMonth)))
          .getSingleOrNull();

      if (plan == null) {
        final planId = await into(budgetPlans).insert(
          BudgetPlansCompanion.insert(
            month: normalizedMonth,
            incomeReference: const Value(0),
          ),
        );

        await batch((b) {
          b.insertAll(budgetAllocations, [
            BudgetAllocationsCompanion.insert(
              planId: planId,
              group: 'kebutuhan',
              percent: const Value(50),
              amount: const Value(0),
            ),
            BudgetAllocationsCompanion.insert(
              planId: planId,
              group: 'keinginan',
              percent: const Value(30),
              amount: const Value(0),
            ),
            BudgetAllocationsCompanion.insert(
              planId: planId,
              group: 'tabungan',
              percent: const Value(20),
              amount: const Value(0),
            ),
          ]);
        });

        plan = await (select(budgetPlans)
          ..where((p) => p.id.equals(planId)))
            .getSingle();
      }

      final allocations = await (select(budgetAllocations)
        ..where((a) => a.planId.equals(plan!.id)))
          .get();

      return BudgetPlanBundle(
        plan: plan,
        groupAllocations: allocations,
      );
    });
  }

  /// Memperbarui pemasukan acuan bulanan dan persentase 3 pos utama (total wajib 100%).
  Future<void> updatePlanConfiguration({
    required int planId,
    required int incomeReference,
    required int kebutuhanPercent,
    required int keinginanPercent,
    required int tabunganPercent,
  }) async {
    if (incomeReference < 0) {
      throw ArgumentError('Pemasukan acuan tidak boleh negatif.');
    }
    if (kebutuhanPercent + keinginanPercent + tabunganPercent != 100) {
      throw ArgumentError('Total persentase anggaran harus tepat 100%.');
    }

    int calcAmount(int pct) => ((incomeReference * pct) + 50) ~/ 100;

    await transaction(() async {
      await (update(budgetPlans)..where((p) => p.id.equals(planId))).write(
        BudgetPlansCompanion(incomeReference: Value(incomeReference)),
      );

      final groupPercents = <String, int>{
        'kebutuhan': kebutuhanPercent,
        'keinginan': keinginanPercent,
        'tabungan': tabunganPercent,
      };

      for (final entry in groupPercents.entries) {
        final updatedRows = await (update(budgetAllocations)
          ..where(
                (a) =>
            a.planId.equals(planId) &
            a.group.equals(entry.key) &
            a.categoryId.isNull() &
            a.goalId.isNull(),
          ))
            .write(
          BudgetAllocationsCompanion(
            percent: Value(entry.value),
            amount: Value(calcAmount(entry.value)),
          ),
        );

        if (updatedRows == 0) {
          await into(budgetAllocations).insert(
            BudgetAllocationsCompanion.insert(
              planId: planId,
              group: entry.key,
              percent: Value(entry.value),
              amount: Value(calcAmount(entry.value)),
            ),
          );
        }
      }
    });
  }

  /// Menghitung pengeluaran aktual per pos (Kebutuhan vs Keinginan) pada bulan tertentu
  /// menggunakan agregasi SQL (GROUP BY) pada transaksi aktif.
  Stream<MonthlyPosSpending> watchMonthlyPosSpending(DateTime month) {
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 1);
    final sumExp = transactions.amount.sum();

    final query = selectOnly(transactions).join([
      leftOuterJoin(
        categories,
        categories.id.equalsExp(transactions.categoryId),
      ),
    ])
      ..addColumns([categories.name, sumExp])
      ..where(
        transactions.deletedAt.isNull() &
        transactions.kind.equals('expense') &
        transactions.date.isBiggerOrEqualValue(startOfMonth) &
        transactions.date.isSmallerThanValue(endOfMonth),
      )
      ..groupBy([categories.name]);

    return query.watch().map((rows) {
      int kebutuhan = 0;
      int keinginan = 0;

      for (final row in rows) {
        final catName = (row.read(categories.name) ?? '').trim().toLowerCase();
        final amount = row.read(sumExp) ?? 0;

        if (catName == 'hiburan') {
          keinginan += amount;
        } else {
          kebutuhan += amount;
        }
      }

      return MonthlyPosSpending(
        kebutuhanSpent: kebutuhan,
        keinginanSpent: keinginan,
      );
    });
  }
}