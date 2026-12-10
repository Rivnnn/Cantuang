import 'dart:math';
import 'package:drift/drift.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/database/tables.dart';
import 'package:catat_uang/domain/entities/csv_import_result.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';

part 'transaction_dao.g.dart';

class CategoryExpenseRow {
  final int? categoryId;
  final String categoryName;
  final String categoryIcon;
  final int totalAmount;
  final int transactionCount;

  const CategoryExpenseRow({
    required this.categoryId,
    required this.categoryName,
    required this.categoryIcon,
    required this.totalAmount,
    required this.transactionCount,
  });

  int get amount => totalAmount;
}

class MonthlyCashflowSummary {
  final int totalIncome;
  final int totalExpense;
  final int totalPositiveAdjustment;
  final int totalNegativeAdjustment;

  const MonthlyCashflowSummary({
    required this.totalIncome,
    required this.totalExpense,
    this.totalPositiveAdjustment = 0,
    this.totalNegativeAdjustment = 0,
  });

  int get netCashflow => totalIncome - totalExpense;
}

class MonthlyTrendRow {
  final DateTime month;
  final int income;
  final int expense;

  const MonthlyTrendRow({
    required this.month,
    required this.income,
    required this.expense,
  });

  int get totalIncome => income;
  int get totalExpense => expense;
}

@DriftAccessor(tables: [Transactions])
class TransactionDao extends DatabaseAccessor<AppDatabase>
    with _$TransactionDaoMixin {
  TransactionDao(super.db);

  Future<List<Transaction>> getAllActiveTransactions() {
    return (select(transactions)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
            (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]))
        .get();
  }

  Stream<List<Transaction>> watchAllActiveTransactions() {
    return (select(transactions)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
            (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]))
        .watch();
  }

  /// Memantau jumlah total transaksi aktif secara ringan (memanfaatkan indeks deleted_at).
  Stream<int> watchActiveTransactionCount() {
    final countExp = transactions.id.count();
    final query = selectOnly(transactions)
      ..addColumns([countExp])
      ..where(transactions.deletedAt.isNull());
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  /// Query bertahap (paging) dengan memanfaatkan indeks date, category_id, source_id, dan deleted_at.
  Future<List<Transaction>> fetchPagedTransactions({
    required int limit,
    required int offset,
    DateTime? month,
    int? categoryId,
    int? sourceId,
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
    int? minAmount,
    int? maxAmount,
  }) {
    final query = select(transactions)..where((t) => t.deletedAt.isNull());

    if (month != null) {
      final startOfMonth = DateTime(month.year, month.month, 1);
      final endOfMonth = DateTime(month.year, month.month + 1, 1);
      query.where(
        (t) =>
            t.date.isBiggerOrEqualValue(startOfMonth) &
            t.date.isSmallerThanValue(endOfMonth),
      );
    }

    if (startDate != null) {
      final sDate = DateTime(startDate.year, startDate.month, startDate.day);
      query.where((t) => t.date.isBiggerOrEqualValue(sDate));
    }

    if (endDate != null) {
      final eDate = DateTime(endDate.year, endDate.month, endDate.day)
          .add(const Duration(days: 1));
      query.where((t) => t.date.isSmallerThanValue(eDate));
    }

    if (minAmount != null) {
      query.where((t) => t.amount.isBiggerOrEqualValue(minAmount));
    }

    if (maxAmount != null) {
      query.where((t) => t.amount.isSmallerOrEqualValue(maxAmount));
    }

    if (categoryId != null) {
      query.where((t) => t.categoryId.equals(categoryId));
    }

    if (sourceId != null) {
      query.where(
        (t) => t.sourceId.equals(sourceId) | t.targetSourceId.equals(sourceId),
      );
    }

    final trimmedSearch = searchQuery?.trim() ?? '';
    if (trimmedSearch.isNotEmpty) {
      final pattern = '%${trimmedSearch.toLowerCase()}%';
      query.where((t) => t.note.lower().like(pattern));
    }

    query
      ..orderBy([
            (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ])
      ..limit(limit, offset: offset);

    return query.get();
  }

  /// Agregasi SQL `GROUP BY` pengeluaran aktif per kategori pada bulan tertentu.
  /// Transaksi `transfer` dan `adjustment` tidak dihitung sebagai pengeluaran.
  Future<List<CategoryExpenseRow>> getMonthlyExpenseByCategory(
      DateTime month,
      ) async {
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 1);
    final cats = attachedDatabase.categories;

    final sumAmount = transactions.amount.sum();
    final countTx = transactions.id.count();

    final query = selectOnly(transactions).join([
      leftOuterJoin(cats, cats.id.equalsExp(transactions.categoryId)),
    ])
      ..addColumns([
        transactions.categoryId,
        cats.name,
        cats.icon,
        sumAmount,
        countTx,
      ])
      ..where(
        transactions.deletedAt.isNull() &
        transactions.kind.equals('expense') &
        transactions.date.isBiggerOrEqualValue(startOfMonth) &
        transactions.date.isSmallerThanValue(endOfMonth),
      )
      ..groupBy([transactions.categoryId, cats.name, cats.icon])
      ..orderBy([
        OrderingTerm(expression: sumAmount, mode: OrderingMode.desc),
      ]);

    final rows = await query.get();
    return rows.map((row) {
      return CategoryExpenseRow(
        categoryId: row.read(transactions.categoryId),
        categoryName: row.read(cats.name) ?? 'Lainnya',
        categoryIcon: row.read(cats.icon) ?? 'category_outlined',
        totalAmount: row.read(sumAmount) ?? 0,
        transactionCount: row.read(countTx) ?? 0,
      );
    }).toList(growable: false);
  }

  /// Agregasi SQL `GROUP BY kind` untuk ringkasan pemasukan & pengeluaran bulan tertentu.
  Future<MonthlyCashflowSummary> getMonthlyCashflowSummary(
      DateTime month,
      ) async {
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 1);
    final sumAmount = transactions.amount.sum();

    final query = selectOnly(transactions)
      ..addColumns([transactions.kind, sumAmount])
      ..where(
        transactions.deletedAt.isNull() &
        transactions.date.isBiggerOrEqualValue(startOfMonth) &
        transactions.date.isSmallerThanValue(endOfMonth),
      )
      ..groupBy([transactions.kind]);

    final rows = await query.get();
    int totalIncome = 0;
    int totalExpense = 0;

    for (final row in rows) {
      final kind = row.read(transactions.kind);
      final total = row.read(sumAmount) ?? 0;
      if (kind == 'income') {
        totalIncome = total;
      } else if (kind == 'expense') {
        totalExpense = total;
      }
    }

    // Hitung total penyesuaian rekonsiliasi secara terpisah sebagai catatan info
    final adjRows = await (select(transactions)
      ..where(
            (t) =>
        t.deletedAt.isNull() &
        t.kind.equals('adjustment') &
        t.date.isBiggerOrEqualValue(startOfMonth) &
        t.date.isSmallerThanValue(endOfMonth),
      ))
        .get();

    int posAdj = 0;
    int negAdj = 0;
    for (final adj in adjRows) {
      final note = adj.note ?? '';
      if (note.startsWith(TransactionEntity.negativeAdjustmentPrefix)) {
        negAdj += adj.amount;
      } else {
        posAdj += adj.amount;
      }
    }

    return MonthlyCashflowSummary(
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      totalPositiveAdjustment: posAdj,
      totalNegativeAdjustment: negAdj,
    );
  }

  /// Agregasi SQL `GROUP BY` untuk tren pemasukan vs pengeluaran selama [monthCount] bulan terakhir.
  Future<List<MonthlyTrendRow>> getMonthlyTrend({
    required DateTime endMonth,
    int monthCount = 6,
  }) async {
    final startMonth = DateTime(endMonth.year, endMonth.month - (monthCount - 1), 1);
    final exclusiveEnd = DateTime(endMonth.year, endMonth.month + 1, 1);

    final yearExpr = transactions.date.year;
    final monthExpr = transactions.date.month;
    final sumAmount = transactions.amount.sum();

    final query = selectOnly(transactions)
      ..addColumns([yearExpr, monthExpr, transactions.kind, sumAmount])
      ..where(
        transactions.deletedAt.isNull() &
        (transactions.kind.equals('income') |
        transactions.kind.equals('expense')) &
        transactions.date.isBiggerOrEqualValue(startMonth) &
        transactions.date.isSmallerThanValue(exclusiveEnd),
      )
      ..groupBy([yearExpr, monthExpr, transactions.kind]);

    final rows = await query.get();
    final incomeByKey = <String, int>{};
    final expenseByKey = <String, int>{};

    for (final row in rows) {
      final y = row.read(yearExpr);
      final m = row.read(monthExpr);
      final kind = row.read(transactions.kind);
      final amount = row.read(sumAmount) ?? 0;
      if (y == null || m == null) continue;

      final key = '$y-$m';
      if (kind == 'income') {
        incomeByKey[key] = amount;
      } else if (kind == 'expense') {
        expenseByKey[key] = amount;
      }
    }

    return List<MonthlyTrendRow>.generate(monthCount, (idx) {
      final target = DateTime(startMonth.year, startMonth.month + idx, 1);
      final key = '${target.year}-${target.month}';
      return MonthlyTrendRow(
        month: target,
        income: incomeByKey[key] ?? 0,
        expense: expenseByKey[key] ?? 0,
      );
    });
  }

  /// Mengambil sourceId dari transaksi terbaru untuk default sumber dana terakhir dipakai.
  Future<int?> getLastUsedSourceId() async {
    final latest = await (select(transactions)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
            (t) =>
            OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ])
      ..limit(1))
        .getSingleOrNull();
    return latest?.sourceId;
  }

  Future<int> insertTransaction(TransactionsCompanion entry) {
    return into(transactions).insert(entry);
  }

  /// Menyimpan transaksi secara atomik sekaligus menaikkan usage_count kategori
  /// dan mencatat biaya admin transfer sebagai pengeluaran terpisah jika ada.
  Future<int> saveTransactionWithCategoryUsage({
    required TransactionsCompanion entry,
    int? categoryIdToIncrement,
    TransactionsCompanion? optionalAdminFeeEntry,
    int? adminFeeCategoryId,
  }) {
    return transaction(() async {
      final insertedId = await into(transactions).insert(entry);

      if (categoryIdToIncrement != null) {
        await customStatement(
          'UPDATE categories SET usage_count = usage_count + 1 WHERE id = ?',
          [categoryIdToIncrement],
        );
      }

      if (optionalAdminFeeEntry != null) {
        await into(transactions).insert(optionalAdminFeeEntry);
        if (adminFeeCategoryId != null) {
          await customStatement(
            'UPDATE categories SET usage_count = usage_count + 1 WHERE id = ?',
            [adminFeeCategoryId],
          );
        }
      }

      return insertedId;
    });
  }

  /// Menyisipkan kumpulan transaksi hasil validasi impor CSV secara atomik.
  Future<int> importTransactionsBatch(
      List<ParsedCsvTransaction> items,
      ) async {
    if (items.isEmpty) return 0;

    return transaction(() async {
      final existingSources =
      await attachedDatabase.fundingSourceDao.getAllSources();
      final sourceIdByLowerName = <String, int>{
        for (final s in existingSources) s.name.trim().toLowerCase(): s.id,
      };

      final existingCategories =
      await attachedDatabase.categoryDao.getAllCategories();
      final categoryIdByKey = <String, int>{
        for (final c in existingCategories)
          '${c.kind}|${c.name.trim().toLowerCase()}': c.id,
      };

      Future<int> getOrCreateSourceId(String rawName) async {
        final key = rawName.trim().toLowerCase();
        final cached = sourceIdByLowerName[key];
        if (cached != null) return cached;

        final newId = await attachedDatabase.fundingSourceDao.insertSource(
          FundingSourcesCompanion.insert(
            name: rawName.trim(),
            type: 'lainnya',
            mode: 'detail',
            initialBalance: const Value(0),
          ),
        );
        sourceIdByLowerName[key] = newId;
        return newId;
      }

      Future<int> getOrCreateCategoryId(
          String rawName,
          TransactionKind kind,
          ) async {
        final dbKind =
        kind == TransactionKind.income ? 'income' : 'expense';
        final key = '$dbKind|${rawName.trim().toLowerCase()}';
        final cached = categoryIdByKey[key];
        if (cached != null) return cached;

        final newId = await attachedDatabase.categoryDao.insertCategory(
          CategoriesCompanion.insert(
            name: rawName.trim(),
            kind: dbKind,
            icon: rawName.trim().toLowerCase() == 'tidak tercatat'
                ? 'help_outline'
                : 'category_outlined',
          ),
        );
        categoryIdByKey[key] = newId;
        return newId;
      }

      int insertedCount = 0;
      for (final item in items) {
        final sourceId = await getOrCreateSourceId(item.sourceName);
        int? targetSourceId;
        int? categoryId;

        if (item.kind == TransactionKind.transfer) {
          targetSourceId = await getOrCreateSourceId(item.targetSourceName);
        } else {
          categoryId =
          await getOrCreateCategoryId(item.categoryName, item.kind);
        }

        await into(transactions).insert(
          TransactionsCompanion.insert(
            date: item.date,
            amount: item.amount,
            kind: item.kind.toDbString(),
            sourceId: sourceId,
            targetSourceId: Value(targetSourceId),
            categoryId: Value(categoryId),
            note: Value(item.note),
          ),
        );
        insertedCount++;
      }

      return insertedCount;
    });
  }

  Future<bool> updateTransaction(Transaction tx) {
    return update(transactions).replace(tx);
  }

  Future<int> softDeleteTransaction(int id) {
    return (update(transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(deletedAt: Value(DateTime.now())),
    );
  }

  Future<int> restoreTransaction(int id) {
    return (update(transactions)..where((t) => t.id.equals(id))).write(
      const TransactionsCompanion(deletedAt: Value(null)),
    );
  }

  /// Fungsi pengisi data palsu (default 5.000 transaksi) menggunakan batch insert.
  Future<int> seedDummyTransactions({int count = 5000}) async {
    var sources = await attachedDatabase.fundingSourceDao.getAllSources();
    if (sources.isEmpty) {
      await attachedDatabase.fundingSourceDao.insertSource(
        FundingSourcesCompanion.insert(
          name: 'Tunai Dompet',
          type: 'tunai',
          mode: 'detail',
          initialBalance: const Value(2500000),
        ),
      );
      await attachedDatabase.fundingSourceDao.insertSource(
        FundingSourcesCompanion.insert(
          name: 'Bank BCA',
          type: 'bank',
          mode: 'detail',
          initialBalance: const Value(15000000),
        ),
      );
      await attachedDatabase.fundingSourceDao.insertSource(
        FundingSourcesCompanion.insert(
          name: 'GoPay',
          type: 'ewallet',
          mode: 'detail',
          initialBalance: const Value(1000000),
        ),
      );
      sources = await attachedDatabase.fundingSourceDao.getAllSources();
    }

    final allCategories = await attachedDatabase.categoryDao.getAllCategories();
    final expenseCategories = allCategories
        .where((c) => c.kind == 'expense' && c.name != 'Tidak tercatat')
        .toList();
    final incomeCategories =
    allCategories.where((c) => c.kind == 'income').toList();

    final random = Random(42);
    final now = DateTime.now();
    final baseDate = DateTime(now.year, now.month, now.day);

    const sampleNotes = <String>[
      '[UJI] Makan siang warteg',
      '[UJI] Kopi susu gula aren',
      '[UJI] Isi bensin motor',
      '[UJI] Belanja kebutuhan bulanan',
      '[UJI] Bayar listrik & internet',
      '[UJI] Ongkos ojek online',
      '[UJI] Nonton bioskop akhir pekan',
      '[UJI] Beli buku & alat tulis',
      '[UJI] Gaji bulanan',
      '[UJI] Bonus proyek freelance',
      '[UJI] Top up saldo e-wallet',
    ];

    final entries = List<TransactionsCompanion>.generate(count, (index) {
      final daysAgo = random.nextInt(365);
      final txDate = baseDate.subtract(Duration(days: daysAgo));
      final roll = random.nextInt(100);

      final source = sources[random.nextInt(sources.length)];

      if (roll < 75 && expenseCategories.isNotEmpty) {
        final category =
        expenseCategories[random.nextInt(expenseCategories.length)];
        final amount = (random.nextInt(150) + 5) * 1000;
        return TransactionsCompanion.insert(
          date: txDate,
          amount: amount,
          kind: 'expense',
          sourceId: source.id,
          categoryId: Value(category.id),
          note: Value(sampleNotes[random.nextInt(8)]),
        );
      } else if (roll < 90 && incomeCategories.isNotEmpty) {
        final category =
        incomeCategories[random.nextInt(incomeCategories.length)];
        final amount = (random.nextInt(50) + 5) * 100000;
        return TransactionsCompanion.insert(
          date: txDate,
          amount: amount,
          kind: 'income',
          sourceId: source.id,
          categoryId: Value(category.id),
          note: Value(sampleNotes[8 + random.nextInt(2)]),
        );
      } else if (sources.length >= 2) {
        final otherSources =
        sources.where((s) => s.id != source.id).toList();
        final target = otherSources[random.nextInt(otherSources.length)];
        final amount = (random.nextInt(20) + 1) * 50000;
        return TransactionsCompanion.insert(
          date: txDate,
          amount: amount,
          kind: 'transfer',
          sourceId: source.id,
          targetSourceId: Value(target.id),
          note: Value(sampleNotes[10]),
        );
      } else {
        final category = expenseCategories.first;
        return TransactionsCompanion.insert(
          date: txDate,
          amount: 15000,
          kind: 'expense',
          sourceId: source.id,
          categoryId: Value(category.id),
          note: const Value('[UJI] Transaksi harian'),
        );
      }
    });

    await batch((b) {
      b.insertAll(transactions, entries);
    });

    return count;
  }

  /// Menghapus seluruh transaksi hasil simulasi uji performa ([UJI]).
  Future<int> deleteDummyTransactions() {
    return (delete(transactions)..where((t) => t.note.like('[UJI]%'))).go();
  }
}