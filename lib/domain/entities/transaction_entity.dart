enum TransactionKind {
  income,
  expense,
  transfer,
  adjustment;

  static TransactionKind fromString(String value) {
    switch (value.trim().toLowerCase()) {
      case 'income':
      case 'pemasukan':
        return TransactionKind.income;
      case 'expense':
      case 'pengeluaran':
        return TransactionKind.expense;
      case 'transfer':
        return TransactionKind.transfer;
      case 'adjustment':
      case 'penyesuaian':
        return TransactionKind.adjustment;
      default:
        throw ArgumentError('Jenis transaksi tidak dikenal: $value');
    }
  }

  String toDbString() {
    switch (this) {
      case TransactionKind.income:
        return 'income';
      case TransactionKind.expense:
        return 'expense';
      case TransactionKind.transfer:
        return 'transfer';
      case TransactionKind.adjustment:
        return 'adjustment';
    }
  }
}

class TransactionEntity {
  static const String positiveAdjustmentPrefix = '[+]';
  static const String negativeAdjustmentPrefix = '[-]';

  final int id;
  final DateTime date;
  final int amount; // selalu positif dalam Rupiah (int)
  final TransactionKind kind;
  final int sourceId;
  final int? targetSourceId; // khusus transfer
  final int? categoryId;
  final String? note;
  final DateTime? createdAt;
  final DateTime? deletedAt;

  const TransactionEntity({
    required this.id,
    required this.date,
    required this.amount,
    required this.kind,
    required this.sourceId,
    this.targetSourceId,
    this.categoryId,
    this.note,
    this.createdAt,
    this.deletedAt,
  }) : assert(amount >= 0, 'Nominal transaksi (amount) harus selalu positif.');

  bool get isDeleted => deletedAt != null;

  /// Mengembalikan nilai penyesuaian bertanda (+/-) dengan tetap menjaga
  /// kolom `amount` di database selalu bernilai positif.
  int get signedAdjustmentAmount {
    if (kind != TransactionKind.adjustment) {
      return 0;
    }
    final trimmedNote = note?.trim() ?? '';
    if (trimmedNote.startsWith(negativeAdjustmentPrefix)) {
      return -amount;
    }
    return amount;
  }

  /// Helper untuk menyusun catatan terstandar pada transaksi penyesuaian rekonsiliasi.
  static String formatAdjustmentNote({
    required bool isPositive,
    String? customNote,
  }) {
    final prefix =
    isPositive ? positiveAdjustmentPrefix : negativeAdjustmentPrefix;
    final cleanNote = customNote?.trim() ?? '';
    if (cleanNote.isEmpty) {
      return '$prefix Penyesuaian rekonsiliasi saldo';
    }
    return '$prefix $cleanNote';
  }

  TransactionEntity copyWith({
    int? id,
    DateTime? date,
    int? amount,
    TransactionKind? kind,
    int? sourceId,
    int? targetSourceId,
    bool clearTargetSourceId = false,
    int? categoryId,
    bool clearCategoryId = false,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return TransactionEntity(
      id: id ?? this.id,
      date: date ?? this.date,
      amount: amount ?? this.amount,
      kind: kind ?? this.kind,
      sourceId: sourceId ?? this.sourceId,
      targetSourceId:
      clearTargetSourceId ? null : (targetSourceId ?? this.targetSourceId),
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      note: clearNote ? null : (note ?? this.note),
      createdAt: createdAt ?? this.createdAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TransactionEntity &&
        other.id == id &&
        other.date == date &&
        other.amount == amount &&
        other.kind == kind &&
        other.sourceId == sourceId &&
        other.targetSourceId == targetSourceId &&
        other.categoryId == categoryId &&
        other.note == note &&
        other.createdAt == createdAt &&
        other.deletedAt == deletedAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      date,
      amount,
      kind,
      sourceId,
      targetSourceId,
      categoryId,
      note,
      createdAt,
      deletedAt,
    );
  }

  @override
  String toString() {
    return 'TransactionEntity(id: $id, date: $date, amount: $amount, '
        'kind: ${kind.name}, sourceId: $sourceId, '
        'targetSourceId: $targetSourceId, deletedAt: $deletedAt)';
  }
}