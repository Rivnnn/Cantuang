import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';

class ReconciliationPlan {
  final int recordedBalance;
  final int actualBalance;
  final int difference; // actualBalance - recordedBalance
  final TransactionEntity? adjustmentTransaction;

  const ReconciliationPlan({
    required this.recordedBalance,
    required this.actualBalance,
    required this.difference,
    this.adjustmentTransaction,
  });

  bool get hasDifference => difference != 0;
  bool get isPositiveAdjustment => difference > 0;
}

class ReconciliationService {
  const ReconciliationService();

  /// Menyusun rencana rekonsiliasi saldo sumber dana sesuai Aturan Bisnis #4 PRD:
  /// - Membandingkan saldo tercatat di aplikasi dengan saldo nyata (keduanya `int` Rupiah).
  /// - Jika selisih == 0, tidak ada transaksi penyesuaian yang dibuat.
  /// - Jika selisih != 0, menghasilkan transaksi `adjustment` sebesar `selisih.abs()`
  ///   dengan kategori `'Tidak tercatat'` dan penanda arah (`+` atau `-`) pada catatan.
  ReconciliationPlan prepareReconciliation({
    required FundingSourceEntity source,
    required int recordedBalance,
    required int actualBalance,
    required int unrecordedCategoryId,
    required DateTime date,
    String? customNote,
  }) {
    final difference = actualBalance - recordedBalance;
    if (difference == 0) {
      return ReconciliationPlan(
        recordedBalance: recordedBalance,
        actualBalance: actualBalance,
        difference: 0,
        adjustmentTransaction: null,
      );
    }

    final normalizedDate = DateTime(date.year, date.month, date.day);
    final trimmedCustom = customNote?.trim() ?? '';
    final defaultDesc = trimmedCustom.isEmpty
        ? 'Rekonsiliasi saldo ${source.name}'
        : trimmedCustom;

    final formattedNote = TransactionEntity.formatAdjustmentNote(
      isPositive: difference > 0,
      customNote: defaultDesc,
    );

    final adjustmentTx = TransactionEntity(
      id: 0,
      date: normalizedDate,
      amount: difference.abs(),
      kind: TransactionKind.adjustment,
      sourceId: source.id,
      categoryId: unrecordedCategoryId,
      note: formattedNote,
    );

    return ReconciliationPlan(
      recordedBalance: recordedBalance,
      actualBalance: actualBalance,
      difference: difference,
      adjustmentTransaction: adjustmentTx,
    );
  }
}