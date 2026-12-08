import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/database/daos/budget_dao.dart';
import 'package:catat_uang/domain/entities/budget_models.dart';
import 'package:catat_uang/domain/entities/goal_entity.dart';
import 'package:catat_uang/domain/services/goal_budget_calculator.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';

class BudgetGroupProgress {
  final String groupKey; // kebutuhan, keinginan, tabungan
  final String label;
  final int percent;
  final int allocatedAmount;
  final int spentAmount;

  const BudgetGroupProgress({
    required this.groupKey,
    required this.label,
    required this.percent,
    required this.allocatedAmount,
    required this.spentAmount,
  });

  int get remainingAmount => allocatedAmount - spentAmount;

  /// Persentase pemakaian pos anggaran (0..100+) dalam bilangan bulat int.
  int get usagePercent {
    if (allocatedAmount <= 0) {
      return spentAmount > 0 ? 100 : 0;
    }
    return (spentAmount * 100) ~/ allocatedAmount;
  }

  /// Peringatan di 80% sesuai kriteria penerimaan F7 PRD.
  bool get isWarning80 => allocatedAmount > 0 && usagePercent >= 80;

  bool get isOverBudget => allocatedAmount > 0 && spentAmount > allocatedAmount;
}

class GoalBudgetOverview {
  final DateTime month;
  final BudgetPlanBundle planBundle;
  final List<BudgetGroupProgress> budgetGroups;
  final int totalBudgetAllocated;
  final int totalBudgetSpent;
  final int totalBudgetRemaining;
  final FeasibilityResult feasibility;

  const GoalBudgetOverview({
    required this.month,
    required this.planBundle,
    required this.budgetGroups,
    required this.totalBudgetAllocated,
    required this.totalBudgetSpent,
    required this.totalBudgetRemaining,
    required this.feasibility,
  });
}

final currentBudgetMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, 1);
});

final allGoalsStreamProvider = StreamProvider<List<GoalEntity>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.goalDao.watchAllGoalsWithCollected();
});

final budgetPlanBundleProvider =
FutureProvider.family<BudgetPlanBundle, DateTime>((ref, month) {
  final db = ref.watch(appDatabaseProvider);
  return db.budgetDao.getOrCreatePlanForMonth(month);
});

final monthlyPosSpendingProvider =
StreamProvider.family<MonthlyPosSpending, DateTime>((ref, month) {
  final db = ref.watch(appDatabaseProvider);
  return db.budgetDao.watchMonthlyPosSpending(month);
});

final monthlyGoalAllocationsTotalProvider =
StreamProvider.family<int, DateTime>((ref, month) {
  final db = ref.watch(appDatabaseProvider);
  return db.goalDao.watchMonthlyGoalAllocationsTotal(month);
});

final goalBudgetOverviewProvider =
Provider<AsyncValue<GoalBudgetOverview>>((ref) {
  final month = ref.watch(currentBudgetMonthProvider);
  final goalsAsync = ref.watch(allGoalsStreamProvider);
  final planAsync = ref.watch(budgetPlanBundleProvider(month));
  final spendingAsync = ref.watch(monthlyPosSpendingProvider(month));
  final goalAllocAsync = ref.watch(monthlyGoalAllocationsTotalProvider(month));

  if (goalsAsync.isLoading ||
      planAsync.isLoading ||
      spendingAsync.isLoading ||
      goalAllocAsync.isLoading) {
    return const AsyncValue.loading();
  }

  if (goalsAsync.hasError) {
    return AsyncValue.error(
      goalsAsync.error!,
      goalsAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (planAsync.hasError) {
    return AsyncValue.error(
      planAsync.error!,
      planAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (spendingAsync.hasError) {
    return AsyncValue.error(
      spendingAsync.error!,
      spendingAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (goalAllocAsync.hasError) {
    return AsyncValue.error(
      goalAllocAsync.error!,
      goalAllocAsync.stackTrace ?? StackTrace.current,
    );
  }

  final goals = goalsAsync.value ?? const <GoalEntity>[];
  final bundle = planAsync.value!;
  final spending = spendingAsync.value!;
  final monthlySavingsAllocated = goalAllocAsync.value ?? 0;

  final kebPct = bundle.percentForGroup('kebutuhan');
  final keiPct = bundle.percentForGroup('keinginan');
  final tabPct = bundle.percentForGroup('tabungan');

  final kebAlloc = bundle.amountForGroup('kebutuhan');
  final keiAlloc = bundle.amountForGroup('keinginan');
  final tabAlloc = bundle.amountForGroup('tabungan');

  final groups = <BudgetGroupProgress>[
    BudgetGroupProgress(
      groupKey: 'kebutuhan',
      label: 'Kebutuhan',
      percent: kebPct,
      allocatedAmount: kebAlloc,
      spentAmount: spending.kebutuhanSpent,
    ),
    BudgetGroupProgress(
      groupKey: 'keinginan',
      label: 'Keinginan',
      percent: keiPct,
      allocatedAmount: keiAlloc,
      spentAmount: spending.keinginanSpent,
    ),
    BudgetGroupProgress(
      groupKey: 'tabungan',
      label: 'Tabungan',
      percent: tabPct,
      allocatedAmount: tabAlloc,
      spentAmount: monthlySavingsAllocated,
    ),
  ];

  final totalAllocated = kebAlloc + keiAlloc + tabAlloc;
  final totalSpent =
      spending.kebutuhanSpent + spending.keinginanSpent + monthlySavingsAllocated;
  final totalRemaining = totalAllocated - totalSpent;

  const calculator = GoalBudgetCalculator();
  final feasibility = calculator.cekKelayakan(
    daftarTujuan: goals,
    pemasukanAcuan: bundle.plan.incomeReference,
    persenKebutuhan: kebPct,
    hariIni: DateTime.now(),
  );

  return AsyncValue.data(
    GoalBudgetOverview(
      month: month,
      planBundle: bundle,
      budgetGroups: groups,
      totalBudgetAllocated: totalAllocated,
      totalBudgetSpent: totalSpent,
      totalBudgetRemaining: totalRemaining,
      feasibility: feasibility,
    ),
  );
});

class GoalBudgetActions {
  final Ref _ref;

  GoalBudgetActions(this._ref);

  Future<int> createGoal({
    required String name,
    required int targetAmount,
    required DateTime deadline,
    required int priority,
    required bool isEmergencyFund,
    int initialCollected = 0,
  }) async {
    final db = _ref.read(appDatabaseProvider);
    final goalId = await db.goalDao.insertGoal(
      GoalsCompanion.insert(
        name: name.trim(),
        targetAmount: targetAmount,
        deadline: DateTime(deadline.year, deadline.month, deadline.day),
        priority: Value(priority),
        isEmergencyFund: Value(isEmergencyFund),
      ),
    );

    if (initialCollected > 0) {
      await db.goalDao.insertGoalAllocation(
        goalId: goalId,
        amount: initialCollected,
        date: DateTime.now(),
      );
    }

    return goalId;
  }

  Future<bool> updateGoal({
    required GoalEntity existing,
    required String name,
    required int targetAmount,
    required DateTime deadline,
    required int priority,
    required bool isEmergencyFund,
  }) async {
    final db = _ref.read(appDatabaseProvider);
    return db.goalDao.updateGoal(
      Goal(
        id: existing.id,
        name: name.trim(),
        targetAmount: targetAmount,
        deadline: DateTime(deadline.year, deadline.month, deadline.day),
        priority: priority,
        isEmergencyFund: isEmergencyFund,
        createdAt: existing.createdAt,
      ),
    );
  }

  Future<void> deleteGoal(int goalId) async {
    final db = _ref.read(appDatabaseProvider);
    await db.goalDao.deleteGoal(goalId);
  }

  /// Alokasi virtual ke tujuan tabungan (tidak memindahkan uang antar sumber dana).
  Future<void> allocateToGoal({
    required int goalId,
    required int amount,
    int? sourceId,
    String? goalName,
    DateTime? date,
  }) async {
    final db = _ref.read(appDatabaseProvider);
    await db.goalDao.insertGoalAllocation(
      goalId: goalId,
      amount: amount,
      date: date ?? DateTime.now(),
      sourceId: sourceId,
      goalName: goalName,
    );
  }

  Future<void> updateBudgetPlan({
    required DateTime month,
    required int planId,
    required int incomeReference,
    required int kebutuhanPercent,
    required int keinginanPercent,
    required int tabunganPercent,
  }) async {
    final db = _ref.read(appDatabaseProvider);
    await db.budgetDao.updatePlanConfiguration(
      planId: planId,
      incomeReference: incomeReference,
      kebutuhanPercent: kebutuhanPercent,
      keinginanPercent: keinginanPercent,
      tabunganPercent: tabunganPercent,
    );
    _ref.invalidate(budgetPlanBundleProvider(month));
  }
}

final goalBudgetActionsProvider = Provider<GoalBudgetActions>((ref) {
  return GoalBudgetActions(ref);
});