import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';

class TransferCreationPlan {
  final TransactionEntity transferTransaction;
  final TransactionEntity? adminFeeTransaction;

  const TransferCreationPlan({
    required this.transferTransaction,
    this.adminFeeTransaction,
  });
}

class TransferService {
  const TransferService();

  /// Menyusun rencana transaksi transfer antar sumber dana sesuai F3 & Aturan Bisnis #1, #3 PRD:
  /// - Nominal transfer dan biaya admin memakai bilangan bulat Rupiah (`int`).
  /// - Sumber dana asal dan tujuan harus berbeda dan keduanya berstatus aktif.
  /// - Biaya admin opsional (> 0) dicatat sebagai transaksi `expense` terpisah pada sumber dana asal.
  TransferCreationPlan prepareTransfer({
    required FundingSourceEntity source,
    required FundingSourceEntity target,
    required int amount,
    int adminFee = 0,
    required DateTime date,
    int? adminFeeCategoryId,
    String? note,
  }) {
    if (amount <= 0) {
      throw ArgumentError('Nominal transfer harus lebih dari Rp0.');
    }
    if (adminFee < 0) {
      throw ArgumentError('Biaya admin tidak boleh negatif.');
    }
    if (!source.isActive) {
      throw StateError('Sumber dana asal (${source.name}) sedang nonaktif.');
    }
    if (!target.isActive) {
      throw StateError('Sumber dana tujuan (${target.name}) sedang nonaktif.');
    }
    if (source.id == target.id) {
      throw ArgumentError(
        'Sumber dana asal dan tujuan tidak boleh sama.',
      );
    }

    final normalizedDate = DateTime(date.year, date.month, date.day);
    final trimmedNote = note?.trim() ?? '';

    final transferTx = TransactionEntity(
      id: 0,
      date: normalizedDate,
      amount: amount,
      kind: TransactionKind.transfer,
      sourceId: source.id,
      targetSourceId: target.id,
      note: trimmedNote.isEmpty ? null : trimmedNote,
    );

    TransactionEntity? adminFeeTx;
    if (adminFee > 0) {
      final feeNote = trimmedNote.isEmpty
          ? 'Biaya admin transfer ke ${target.name}'
          : 'Biaya admin transfer ($trimmedNote)';
      adminFeeTx = TransactionEntity(
        id: 0,
        date: normalizedDate,
        amount: adminFee,
        kind: TransactionKind.expense,
        sourceId: source.id,
        categoryId: adminFeeCategoryId,
        note: feeNote,
      );
    }

    return TransferCreationPlan(
      transferTransaction: transferTx,
      adminFeeTransaction: adminFeeTx,
    );
  }
}