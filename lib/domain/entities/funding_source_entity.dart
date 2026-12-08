class FundingSourceEntity {
  final int id;
  final String name;
  final String type; // bank, ewallet, tunai, lainnya
  final String mode; // detail atau pantau
  final int initialBalance;
  final bool isActive;
  final DateTime? createdAt;

  const FundingSourceEntity({
    required this.id,
    required this.name,
    required this.type,
    required this.mode,
    required this.initialBalance,
    this.isActive = true,
    this.createdAt,
  });

  bool get isDetailMode => mode == 'detail';
  bool get isMonitorMode => mode == 'pantau';

  FundingSourceEntity copyWith({
    int? id,
    String? name,
    String? type,
    String? mode,
    int? initialBalance,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return FundingSourceEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      mode: mode ?? this.mode,
      initialBalance: initialBalance ?? this.initialBalance,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FundingSourceEntity &&
        other.id == id &&
        other.name == name &&
        other.type == type &&
        other.mode == mode &&
        other.initialBalance == initialBalance &&
        other.isActive == isActive &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      name,
      type,
      mode,
      initialBalance,
      isActive,
      createdAt,
    );
  }

  @override
  String toString() {
    return 'FundingSourceEntity(id: $id, name: $name, type: $type, '
        'mode: $mode, initialBalance: $initialBalance, isActive: $isActive)';
  }
}