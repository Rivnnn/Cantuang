enum GoalProgressStatus {
  onTrack,
  tertinggal,
  tercapai,
}

class GoalEntity {
  final int id;
  final String name;
  final int targetAmount; // bilangan bulat Rupiah (int)
  final int collectedAmount; // total alokasi terkumpul dalam Rupiah (int)
  final DateTime deadline;
  final int priority;
  final bool isEmergencyFund;
  final DateTime createdAt;

  const GoalEntity({
    required this.id,
    required this.name,
    required this.targetAmount,
    this.collectedAmount = 0,
    required this.deadline,
    this.priority = 1,
    this.isEmergencyFund = false,
    required this.createdAt,
  })  : assert(targetAmount > 0, 'Target tabungan harus lebih dari 0.'),
        assert(collectedAmount >= 0, 'Dana terkumpul tidak boleh negatif.');

  int get remainingAmount {
    final diff = targetAmount - collectedAmount;
    return diff > 0 ? diff : 0;
  }

  bool get isCompleted => collectedAmount >= targetAmount;

  /// Persentase progres bulat (0..100) menggunakan aritmetika integer.
  int get progressPercent {
    if (targetAmount <= 0) return 0;
    if (collectedAmount >= targetAmount) return 100;
    return (collectedAmount * 100) ~/ targetAmount;
  }

  GoalEntity copyWith({
    int? id,
    String? name,
    int? targetAmount,
    int? collectedAmount,
    DateTime? deadline,
    int? priority,
    bool? isEmergencyFund,
    DateTime? createdAt,
  }) {
    return GoalEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      collectedAmount: collectedAmount ?? this.collectedAmount,
      deadline: deadline ?? this.deadline,
      priority: priority ?? this.priority,
      isEmergencyFund: isEmergencyFund ?? this.isEmergencyFund,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GoalEntity &&
        other.id == id &&
        other.name == name &&
        other.targetAmount == targetAmount &&
        other.collectedAmount == collectedAmount &&
        other.deadline == deadline &&
        other.priority == priority &&
        other.isEmergencyFund == isEmergencyFund &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      name,
      targetAmount,
      collectedAmount,
      deadline,
      priority,
      isEmergencyFund,
      createdAt,
    );
  }

  @override
  String toString() {
    return 'GoalEntity(id: $id, name: $name, target: $targetAmount, '
        'collected: $collectedAmount, deadline: $deadline, '
        'isEmergencyFund: $isEmergencyFund)';
  }
}