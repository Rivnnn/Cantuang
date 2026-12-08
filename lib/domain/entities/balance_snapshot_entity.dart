class BalanceSnapshotEntity {
  final int id;
  final int sourceId;
  final DateTime date;
  final int balance; // bilangan bulat Rupiah

  const BalanceSnapshotEntity({
    required this.id,
    required this.sourceId,
    required this.date,
    required this.balance,
  });

  BalanceSnapshotEntity copyWith({
    int? id,
    int? sourceId,
    DateTime? date,
    int? balance,
  }) {
    return BalanceSnapshotEntity(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      date: date ?? this.date,
      balance: balance ?? this.balance,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BalanceSnapshotEntity &&
        other.id == id &&
        other.sourceId == sourceId &&
        other.date == date &&
        other.balance == balance;
  }

  @override
  int get hashCode => Object.hash(id, sourceId, date, balance);

  @override
  String toString() {
    return 'BalanceSnapshotEntity(id: $id, sourceId: $sourceId, '
        'date: $date, balance: $balance)';
  }
}