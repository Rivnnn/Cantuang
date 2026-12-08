import 'package:drift/drift.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/database/tables.dart';
import 'package:catat_uang/domain/entities/goal_entity.dart';

part 'goal_dao.g.dart';

@DriftAccessor(tables: [Goals, GoalAllocations, Transactions])
class GoalDao extends DatabaseAccessor<AppDatabase> with _$GoalDaoMixin {
  GoalDao(super.db);

  Stream<List<GoalEntity>> watchAllGoalsWithCollected() {
    final sumCollected = goalAllocations.amount.sum();
    final query = select(goals).join([
      leftOuterJoin(
        goalAllocations,
        goalAllocations.goalId.equalsExp(goals.id),
      ),
    ])
      ..addColumns([sumCollected])
      ..groupBy([goals.id])
      ..orderBy([
        OrderingTerm(expression: goals.isEmergencyFund, mode: OrderingMode.desc),
        OrderingTerm(expression: goals.deadline, mode: OrderingMode.asc),
        OrderingTerm(expression: goals.priority, mode: OrderingMode.asc),
        OrderingTerm(expression: goals.id, mode: OrderingMode.asc),
      ]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final goalRow = row.readTable(goals);
        final collected = row.read(sumCollected) ?? 0;
        return GoalEntity(
          id: goalRow.id,
          name: goalRow.name,
          targetAmount: goalRow.targetAmount,
          collectedAmount: collected,
          deadline: goalRow.deadline,
          priority: goalRow.priority,
          isEmergencyFund: goalRow.isEmergencyFund,
          createdAt: goalRow.createdAt,
        );
      }).toList(growable: false);
    });
  }

  Stream<int> watchMonthlyGoalAllocationsTotal(DateTime month) {
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 1);
    final sumAmount = goalAllocations.amount.sum();

    final query = selectOnly(goalAllocations)
      ..addColumns([sumAmount])
      ..where(
        goalAllocations.date.isBiggerOrEqualValue(startOfMonth) &
        goalAllocations.date.isSmallerThanValue(endOfMonth),
      );

    return query.watchSingle().map((row) => row.read(sumAmount) ?? 0);
  }

  Future<int> insertGoal(GoalsCompanion entry) {
    return into(goals).insert(entry);
  }

  Future<bool> updateGoal(Goal goal) {
    return update(goals).replace(goal);
  }

  /// Menghapus tujuan tabungan beserta seluruh data alokasinya
  /// (termasuk tujuan yang progresnya sudah 100% selesai).
  Future<int> deleteGoal(int id) {
    return transaction(() async {
      await (delete(goalAllocations)..where((a) => a.goalId.equals(id))).go();
      return (delete(goals)..where((g) => g.id.equals(id))).go();
    });
  }

  /// Mencatat alokasi tujuan tabungan. Jika [sourceId] diisi, otomatis memotong
  /// saldo sumber dana tersebut dan mencatatnya ke tabel `transactions` agar masuk Riwayat.
  Future<int> insertGoalAllocation({
    required int goalId,
    required int amount,
    required DateTime date,
    int? sourceId,
    String? goalName,
  }) {
    return transaction(() async {
      final allocId = await into(goalAllocations).insert(
        GoalAllocationsCompanion.insert(
          goalId: goalId,
          amount: amount,
          date: date,
        ),
      );

      if (sourceId != null) {
        final label = (goalName != null && goalName.trim().isNotEmpty)
            ? '[Tabungan] ${goalName.trim()}'
            : '[Tabungan] Alokasi Tujuan';

        await into(transactions).insert(
          TransactionsCompanion.insert(
            date: date,
            amount: amount,
            kind: 'expense',
            sourceId: sourceId,
            note: Value(label),
          ),
        );
      }

      return allocId;
    });
  }
}