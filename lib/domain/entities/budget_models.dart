import 'package:catat_uang/domain/entities/goal_entity.dart';

enum FeasibilityOptionType {
  extendDeadline,
  lowerTarget,
  reduceWants,
}

class FeasibilitySuggestionOption {
  final FeasibilityOptionType type;
  final String title;
  final String description;

  const FeasibilitySuggestionOption({
    required this.type,
    required this.title,
    required this.description,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FeasibilitySuggestionOption &&
        other.type == type &&
        other.title == title &&
        other.description == description;
  }

  @override
  int get hashCode => Object.hash(type, title, description);
}

class GoalMonthlyPlan {
  final GoalEntity goal;
  final int monthlyNeeded; // kebutuhan per bulan dalam int Rupiah
  final int incomePercent; // persen dari pemasukan acuan (int)
  final int remainingMonths;
  final GoalProgressStatus status;

  const GoalMonthlyPlan({
    required this.goal,
    required this.monthlyNeeded,
    required this.incomePercent,
    required this.remainingMonths,
    required this.status,
  });
}

class FeasibilityResult {
  final bool isFeasible;
  final int totalMonthlySavingsNeeded; // total kebutuhan tabungan per bulan (int)
  final int needsBudgetAmount; // nominal pos Kebutuhan (int)
  final int remainingAfterNeeds; // sisa maksimal setelah pos Kebutuhan (int)
  final int deficitAmount; // selisih kekurangan jika tidak layak (int)
  final List<GoalMonthlyPlan> prioritizedPlans;
  final String? warningMessage;
  final List<FeasibilitySuggestionOption> suggestions;

  const FeasibilityResult({
    required this.isFeasible,
    required this.totalMonthlySavingsNeeded,
    required this.needsBudgetAmount,
    required this.remainingAfterNeeds,
    required this.deficitAmount,
    required this.prioritizedPlans,
    this.warningMessage,
    this.suggestions = const [],
  });
}