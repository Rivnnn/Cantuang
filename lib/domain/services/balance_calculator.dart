import 'package:catat_uang/domain/entities/balance_snapshot_entity.dart';
import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';

class BalanceCalculator {
  const BalanceCalculator();

  /// Menghitung saldo satu sumber dana dalam satuan bulat Rupiah (int).
  ///
  /// - Mode `detail`: initial_balance + pemasukan - pengeluaran
  ///   + transfer masuk - transfer keluar + penyesuaian,
  ///   hanya menghitung transaksi aktif (`deletedAt == null`).
  /// - Mode `pantau`: mengambil saldo snapshot terbaru jika tersedia,
  ///   atau fallback ke `initialBalance` jika belum ada snapshot.
  int saldoSumberDana({
    required int sourceId,
    required List<FundingSourceEntity> sources,
    required List<TransactionEntity> transactions,
    List<BalanceSnapshotEntity> snapshots = const [],
  }) {
    final sourceIndex = sources.indexWhere((s) => s.id == sourceId);
    if (sourceIndex == -1) {
      throw ArgumentError('Sumber dana dengan id $sourceId tidak ditemukan.');
    }

    final source = sources[sourceIndex];

    if (source.isMonitorMode) {
      final sourceSnapshots =
      snapshots.where((snap) => snap.sourceId == sourceId).toList();
      if (sourceSnapshots.isEmpty) {
        return source.initialBalance;
      }

      sourceSnapshots.sort((a, b) {
        final dateComparison = a.date.compareTo(b.date);
        if (dateComparison != 0) return dateComparison;
        return a.id.compareTo(b.id);
      });

      return sourceSnapshots.last.balance;
    }

    int balance = source.initialBalance;

    for (final tx in transactions) {
      if (tx.isDeleted) continue;

      switch (tx.kind) {
        case TransactionKind.income:
          if (tx.sourceId == sourceId) {
            balance += tx.amount;
          }
          break;
        case TransactionKind.expense:
          if (tx.sourceId == sourceId) {
            balance -= tx.amount;
          }
          break;
        case TransactionKind.transfer:
          if (tx.sourceId == sourceId) {
            balance -= tx.amount; // transfer keluar
          }
          if (tx.targetSourceId == sourceId) {
            balance += tx.amount; // transfer masuk
          }
          break;
        case TransactionKind.adjustment:
          if (tx.sourceId == sourceId) {
            balance += tx.signedAdjustmentAmount;
          }
          break;
      }
    }

    return balance;
  }

  /// Menghitung total uang dari seluruh sumber dana yang berstatus aktif (`isActive == true`).
  int totalUang({
    required List<FundingSourceEntity> sources,
    required List<TransactionEntity> transactions,
    List<BalanceSnapshotEntity> snapshots = const [],
  }) {
    int total = 0;
    for (final source in sources) {
      if (!source.isActive) continue;
      total += saldoSumberDana(
        sourceId: source.id,
        sources: sources,
        transactions: transactions,
        snapshots: snapshots,
      );
    }
    return total;
  }
}