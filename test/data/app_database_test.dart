import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/data/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('Membentuk ke-4 tabel wajib sesuai Model Data PRD', () async {
    final result = await db
        .customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
    )
        .get();

    final tableNames = result.map((row) => row.read<String>('name')).toSet();

    expect(
      tableNames,
      containsAll(<String>[
        'funding_sources',
        'categories',
        'transactions',
        'balance_snapshots',
      ]),
    );
  });

  test('Membentuk ke-4 indeks wajib pada tabel transactions', () async {
    final result = await db
        .customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = 'transactions'",
    )
        .get();

    final indexNames = result.map((row) => row.read<String>('name')).toSet();

    expect(
      indexNames,
      containsAll(<String>[
        'idx_transactions_date',
        'idx_transactions_category_id',
        'idx_transactions_source_id',
        'idx_transactions_deleted_at',
      ]),
    );
  });

  test('Mengisi 12 kategori bawaan termasuk kategori Tidak tercatat saat onCreate',
          () async {
        final allCategories = await db.categoryDao.getAllCategories();

        expect(allCategories.length, 12);
        expect(
          allCategories.any((c) => c.name == 'Tidak tercatat' && c.kind == 'expense'),
          isTrue,
        );
        expect(
          allCategories.where((c) => c.kind == 'expense').length,
          9,
        );
        expect(
          allCategories.where((c) => c.kind == 'income').length,
          3,
        );
      });

  test('Operasi dasar DAO: insert sumber dana, transaksi, soft delete, dan restore',
          () async {
        final sourceId = await db.fundingSourceDao.insertSource(
          FundingSourcesCompanion.insert(
            name: 'Tunai Dompet',
            type: 'tunai',
            mode: 'detail',
            initialBalance: const Value(500000),
          ),
        );

        final categories = await db.categoryDao.getAllCategories();
        final makanId =
            categories.firstWhere((c) => c.name == 'Makan & Minum').id;

        final txId = await db.transactionDao.insertTransaction(
          TransactionsCompanion.insert(
            date: DateTime(2026, 11, 25),
            amount: 25000,
            kind: 'expense',
            sourceId: sourceId,
            categoryId: Value(makanId),
            note: const Value('Makan siang'),
          ),
        );

        var activeTxs = await db.transactionDao.getAllActiveTransactions();
        expect(activeTxs.length, 1);
        expect(activeTxs.first.amount, 25000);

        // Soft delete
        await db.transactionDao.softDeleteTransaction(txId);
        activeTxs = await db.transactionDao.getAllActiveTransactions();
        expect(activeTxs, isEmpty);

        // Restore (urungkan)
        await db.transactionDao.restoreTransaction(txId);
        activeTxs = await db.transactionDao.getAllActiveTransactions();
        expect(activeTxs.length, 1);
      });
}