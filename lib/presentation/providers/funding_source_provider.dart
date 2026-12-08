import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';

class WalletSummary {
  final List<FundingSource> allSources;
  final List<FundingSource> activeSources;
  final List<FundingSource> inactiveSources;
  final Map<int, int> balancesBySourceId;
  final int totalMoney;

  const WalletSummary({
    required this.allSources,
    required this.activeSources,
    required this.inactiveSources,
    required this.balancesBySourceId,
    required this.totalMoney,
  });

  int balanceOf(int sourceId) => balancesBySourceId[sourceId] ?? 0;
}

final allSourcesStreamProvider = StreamProvider<List<FundingSource>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.fundingSourceDao.watchAllSources();
});

final allActiveTransactionsStreamProvider =
StreamProvider<List<Transaction>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.transactionDao.watchAllActiveTransactions();
});

final allSnapshotsStreamProvider =
StreamProvider<List<BalanceSnapshot>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.snapshotDao.watchAllSnapshots();
});

final walletSummaryProvider = Provider<AsyncValue<WalletSummary>>((ref) {
  final sourcesAsync = ref.watch(allSourcesStreamProvider);
  final txAsync = ref.watch(allActiveTransactionsStreamProvider);
  final snapshotsAsync = ref.watch(allSnapshotsStreamProvider);

  if (sourcesAsync.isLoading || txAsync.isLoading) {
    return const AsyncValue.loading();
  }
  if (sourcesAsync.hasError) {
    return AsyncValue.error(
      sourcesAsync.error!,
      sourcesAsync.stackTrace ?? StackTrace.current,
    );
  }
  if (txAsync.hasError) {
    return AsyncValue.error(
      txAsync.error!,
      txAsync.stackTrace ?? StackTrace.current,
    );
  }

  final sources = sourcesAsync.value ?? const <FundingSource>[];
  final txs = txAsync.value ?? const <Transaction>[];
  final snapshots = snapshotsAsync.value ?? const <BalanceSnapshot>[];

  // Snapshot terbaru per sumber dana (digunakan untuk mode 'pantau')
  final latestSnapshotBySource = <int, BalanceSnapshot>{};
  for (final snap in snapshots) {
    final existing = latestSnapshotBySource[snap.sourceId];
    if (existing == null ||
        snap.date.isAfter(existing.date) ||
        (snap.date.isAtSameMomentAs(existing.date) && snap.id > existing.id)) {
      latestSnapshotBySource[snap.sourceId] = snap;
    }
  }

  final balances = <int, int>{};
  int totalActiveMoney = 0;

  for (final src in sources) {
    final isMonitor = src.mode == 'pantau';
    final snap = isMonitor ? latestSnapshotBySource[src.id] : null;
    int running = snap != null ? snap.balance : src.initialBalance;

    for (final tx in txs) {
      if (snap != null) {
        final snapDay =
        DateTime(snap.date.year, snap.date.month, snap.date.day);
        final txDay = DateTime(tx.date.year, tx.date.month, tx.date.day);
        final happenedAfterSnapshot =
            tx.createdAt.isAfter(snap.date) || txDay.isAfter(snapDay);
        if (!happenedAfterSnapshot) continue;
      }

      final kind = TransactionKind.fromString(tx.kind);
      switch (kind) {
        case TransactionKind.income:
          if (tx.sourceId == src.id) {
            running += tx.amount;
          }
          break;
        case TransactionKind.expense:
          if (tx.sourceId == src.id) {
            running -= tx.amount;
          }
          break;
        case TransactionKind.transfer:
          if (tx.sourceId == src.id) {
            running -= tx.amount;
          }
          if (tx.targetSourceId == src.id) {
            running += tx.amount;
          }
          break;
        case TransactionKind.adjustment:
          if (tx.sourceId == src.id) {
            final entity = TransactionEntity(
              id: tx.id,
              date: tx.date,
              amount: tx.amount,
              kind: kind,
              sourceId: tx.sourceId,
              targetSourceId: tx.targetSourceId,
              categoryId: tx.categoryId,
              note: tx.note,
              createdAt: tx.createdAt,
              deletedAt: tx.deletedAt,
            );
            running += entity.signedAdjustmentAmount;
          }
          break;
      }
    }

    balances[src.id] = running;
    if (src.isActive) {
      totalActiveMoney += running;
    }
  }

  final activeSources =
  sources.where((s) => s.isActive).toList(growable: false);
  final inactiveSources =
  sources.where((s) => !s.isActive).toList(growable: false);

  return AsyncValue.data(
    WalletSummary(
      allSources: sources,
      activeSources: activeSources,
      inactiveSources: inactiveSources,
      balancesBySourceId: balances,
      totalMoney: totalActiveMoney,
    ),
  );
});

class FundingSourceActions {
  final Ref _ref;

  FundingSourceActions(this._ref);

  Future<int> createSource({
    required String name,
    required String type,
    required String mode,
    required int initialBalance,
    required bool isActive,
  }) async {
    final db = _ref.read(appDatabaseProvider);
    final id = await db.fundingSourceDao.insertSource(
      FundingSourcesCompanion.insert(
        name: name.trim(),
        type: type,
        mode: mode,
        initialBalance: Value(initialBalance),
        isActive: Value(isActive),
      ),
    );
    if (mode == 'pantau') {
      await db.snapshotDao.insertSnapshot(
        BalanceSnapshotsCompanion.insert(
          sourceId: id,
          date: DateTime.now(),
          balance: initialBalance,
        ),
      );
    }
    return id;
  }

  Future<bool> updateSource({
    required FundingSource existing,
    required String name,
    required String type,
    required String mode,
    required int initialBalance,
    required bool isActive,
  }) async {
    final db = _ref.read(appDatabaseProvider);
    return db.fundingSourceDao.updateSource(
      FundingSource(
        id: existing.id,
        name: name.trim(),
        type: type,
        mode: mode,
        initialBalance: initialBalance,
        isActive: isActive,
        createdAt: existing.createdAt,
      ),
    );
  }

  Future<int> toggleSourceActive(int id, bool isActive) {
    final db = _ref.read(appDatabaseProvider);
    return db.fundingSourceDao.setSourceActive(id, isActive);
  }

  Future<int> recordBalanceSnapshot({
    required int sourceId,
    required int newBalance,
    DateTime? date,
  }) {
    final db = _ref.read(appDatabaseProvider);
    return db.snapshotDao.insertSnapshot(
      BalanceSnapshotsCompanion.insert(
        sourceId: sourceId,
        date: date ?? DateTime.now(),
        balance: newBalance,
      ),
    );
  }

  Future<void> executeTransfer({
    required FundingSource source,
    required FundingSource target,
    required int amount,
    int adminFee = 0,
    required DateTime date,
    String? note,
  }) async {
    final db = _ref.read(appDatabaseProvider);
    final trimmedNote = note?.trim();

    TransactionsCompanion? adminFeeEntry;
    int? adminFeeCatId;

    if (adminFee > 0) {
      final adminCat = await db.categoryDao.findByNameAndKind(
        'Biaya Admin',
        'expense',
      );
      adminFeeCatId = adminCat?.id ??
          await db.categoryDao.insertCategory(
            CategoriesCompanion.insert(
              name: 'Biaya Admin',
              kind: 'expense',
              icon: 'payments',
            ),
          );
      adminFeeEntry = TransactionsCompanion.insert(
        date: date,
        amount: adminFee,
        kind: TransactionKind.expense.toDbString(),
        sourceId: source.id,
        categoryId: Value(adminFeeCatId),
        note: Value('Biaya admin transfer ke ${target.name}'),
      );
    }

    await db.transactionDao.saveTransactionWithCategoryUsage(
      entry: TransactionsCompanion.insert(
        date: date,
        amount: amount,
        kind: TransactionKind.transfer.toDbString(),
        sourceId: source.id,
        targetSourceId: Value(target.id),
        note: Value(
          (trimmedNote != null && trimmedNote.isNotEmpty) ? trimmedNote : null,
        ),
      ),
      optionalAdminFeeEntry: adminFeeEntry,
      adminFeeCategoryId: adminFeeCatId,
    );
  }
}

final fundingSourceActionsProvider = Provider<FundingSourceActions>((ref) {
  return FundingSourceActions(ref);
});