import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/history_grouper.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('Paging, query penuh, dan pengelompokan 5.000 transaksi tetap cepat',
          () async {
        final inserted = await db.transactionDao.seedDummyTransactions(count: 5000);
        expect(inserted, 5000);

        // Warm-up JIT agar pengukuran tidak memasukkan biaya kompilasi awal.
        await db.transactionDao.fetchPagedTransactions(limit: 1, offset: 0);

        // 1. Paging halaman pertama (yang dirasakan pengguna di layar Riwayat)
        final swPage = Stopwatch()..start();
        final page1 = await db.transactionDao.fetchPagedTransactions(
          limit: 50,
          offset: 0,
        );
        swPage.stop();
        expect(page1.length, 50);

        // 2. Query seluruh transaksi aktif
        final swQuery = Stopwatch()..start();
        final allRows = await db.transactionDao.getAllActiveTransactions();
        swQuery.stop();
        expect(allRows.length, 5000);

        // 3. Konversi + pengelompokan
        final swGroup = Stopwatch()..start();
        final entities = allRows
            .map((r) => TransactionEntity(
          id: r.id,
          date: r.date,
          amount: r.amount,
          kind: TransactionKind.fromString(r.kind),
          sourceId: r.sourceId,
          targetSourceId: r.targetSourceId,
          categoryId: r.categoryId,
          note: r.note,
        ))
            .toList();
        final groups = const HistoryGrouper().groupByDay(entities);
        swGroup.stop();

        // ignore: avoid_print
        print('Paging: ${swPage.elapsedMilliseconds} ms | '
            'Query semua: ${swQuery.elapsedMilliseconds} ms | '
            'Grouping: ${swGroup.elapsedMilliseconds} ms');

        expect(groups, isNotEmpty);
        expect(swPage.elapsedMilliseconds, lessThan(200));
        expect(
          swPage.elapsedMilliseconds +
              swQuery.elapsedMilliseconds +
              swGroup.elapsedMilliseconds,
          lessThan(2000),
        );
      });
}