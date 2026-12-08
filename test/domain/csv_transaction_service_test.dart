import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/csv_transaction_service.dart';

void main() {
  const service = CsvTransactionService();

  const sources = [
    FundingSourceEntity(
      id: 1,
      name: 'Bank BCA',
      type: 'bank',
      mode: 'detail',
      initialBalance: 5000000,
    ),
    FundingSourceEntity(
      id: 2,
      name: 'GoPay',
      type: 'ewallet',
      mode: 'detail',
      initialBalance: 250000,
    ),
  ];

  const categories = [
    CsvCategoryInfo(id: 1, name: 'Makan & Minum', kind: 'expense'),
    CsvCategoryInfo(id: 10, name: 'Gaji', kind: 'income'),
  ];

  group('CsvTransactionService - Ekspor & Impor CSV', () {
    test('Mengekspor transaksi aktif ke CSV 7 kolom dan mengimpor ulang tanpa duplikat',
            () {
          final existingTxs = [
            TransactionEntity(
              id: 1,
              date: DateTime(2026, 11, 25),
              amount: 35000,
              kind: TransactionKind.expense,
              sourceId: 1,
              categoryId: 1,
              note: 'Makan siang',
            ),
            TransactionEntity(
              id: 2,
              date: DateTime(2026, 11, 25),
              amount: 500000,
              kind: TransactionKind.transfer,
              sourceId: 1,
              targetSourceId: 2,
              note: 'Top up',
            ),
            // Transaksi soft-delete tidak boleh ikut diekspor
            TransactionEntity(
              id: 3,
              date: DateTime(2026, 11, 25),
              amount: 99000,
              kind: TransactionKind.expense,
              sourceId: 1,
              categoryId: 1,
              deletedAt: DateTime(2026, 11, 25, 18, 0),
            ),
          ];

          final exportedCsv = service.exportToCsv(
            transactions: existingTxs,
            sources: sources,
            categories: categories,
          );

          final lines = exportedCsv.trim().split('\n');
          expect(lines.length, 3); // 1 header + 2 transaksi aktif
          expect(
            lines[0],
            'tanggal,jenis,nominal,kategori,sumber dana,tujuan transfer,catatan',
          );
          expect(
            lines[1],
            '2026-11-25,pengeluaran,35000,Makan & Minum,Bank BCA,,Makan siang',
          );
          expect(
            lines[2],
            '2026-11-25,transfer,500000,,Bank BCA,GoPay,Top up',
          );

          // Impor kembali file hasil ekspor terhadap database yang masih memiliki transaksi tersebut
          final reimportPrep = service.parseAndValidateCsv(
            csvContent: exportedCsv,
            existingActiveTransactions: existingTxs,
            existingSources: sources,
            existingCategories: categories,
          );

          expect(reimportPrep.newTransactions, isEmpty);
          expect(reimportPrep.skippedDuplicateCount, 2);
          expect(reimportPrep.failedRows, isEmpty);
        });

    test('Mengimpor transaksi baru sekaligus melewati duplikat secara akurat',
            () {
          final existingTxs = [
            TransactionEntity(
              id: 1,
              date: DateTime(2026, 11, 25),
              amount: 25000,
              kind: TransactionKind.expense,
              sourceId: 1,
              categoryId: 1,
              note: 'Kopi pagi',
            ),
          ];

          const incomingCsv = '''
tanggal,jenis,nominal,kategori,sumber dana,tujuan transfer,catatan
2026-11-25,pengeluaran,25000,Makan & Minum,Bank BCA,,Kopi pagi
2026-11-25,pemasukan,5000000,Gaji,Bank BCA,,Gaji November
''';

          final prep = service.parseAndValidateCsv(
            csvContent: incomingCsv,
            existingActiveTransactions: existingTxs,
            existingSources: sources,
            existingCategories: categories,
          );

          expect(prep.newTransactions.length, 1);
          expect(prep.newTransactions.first.amount, 5000000);
          expect(prep.newTransactions.first.kind, TransactionKind.income);
          expect(prep.skippedDuplicateCount, 1);
          expect(prep.failedRows, isEmpty);
        });

    test('Menolak file CSV yang rusak (kosong, karakter biner, atau tanda kutip tidak tertutup)',
            () {
          // 1. File kosong
          final emptyPrep = service.parseAndValidateCsv(
            csvContent: '   \n  ',
            existingActiveTransactions: const [],
            existingSources: sources,
            existingCategories: categories,
          );
          expect(emptyPrep.newTransactions, isEmpty);
          expect(emptyPrep.failedRows.length, 1);
          expect(emptyPrep.failedRows.first.reason, contains('kosong'));

          // 2. Tanda kutip ganda tidak tertutup (corrupt CSV)
          const unclosedQuoteCsv = '''
tanggal,jenis,nominal,kategori,sumber dana,tujuan transfer,catatan
2026-11-25,pengeluaran,50000,Makan & Minum,Bank BCA,,"Catatan rusak tanpa penutup
''';
          final corruptQuotePrep = service.parseAndValidateCsv(
            csvContent: unclosedQuoteCsv,
            existingActiveTransactions: const [],
            existingSources: sources,
            existingCategories: categories,
          );
          expect(corruptQuotePrep.newTransactions, isEmpty);
          expect(corruptQuotePrep.failedRows.length, 1);
          expect(corruptQuotePrep.failedRows.first.reason, contains('rusak'));

          // 3. Karakter biner / korup
          final binaryCorruptPrep = service.parseAndValidateCsv(
            csvContent: 'tanggal,jenis\u0000\uFFFDcorrupt',
            existingActiveTransactions: const [],
            existingSources: sources,
            existingCategories: categories,
          );
          expect(binaryCorruptPrep.newTransactions, isEmpty);
          expect(binaryCorruptPrep.failedRows.length, 1);
          expect(binaryCorruptPrep.failedRows.first.reason, contains('rusak'));
        });

    test('Mencatat baris dengan kolom tidak lengkap (< 7 kolom) atau data tidak valid tanpa menghentikan baris lain yang sah',
            () {
          const mixedCsv = '''
tanggal,jenis,nominal,kategori,sumber dana,tujuan transfer,catatan
2026-11-25,pengeluaran,15000,Makan & Minum
2026-11-25,pengeluaran,20000,Makan & Minum,Bank BCA,,Baris valid
2026-02-30,pengeluaran,30000,Makan & Minum,Bank BCA,,Tanggal salah
2026-11-25,pengeluaran,12500.50,Makan & Minum,Bank BCA,,Nominal desimal ditolak
2026-11-25,transfer,100000,,Bank BCA,,Transfer tanpa tujuan
''';

          final prep = service.parseAndValidateCsv(
            csvContent: mixedCsv,
            existingActiveTransactions: const [],
            existingSources: sources,
            existingCategories: categories,
          );

          // Hanya baris ke-3 (20.000) yang valid
          expect(prep.newTransactions.length, 1);
          expect(prep.newTransactions.first.amount, 20000);

          // 4 baris gagal dengan nomor baris & alasan yang jelas
          expect(prep.failedRows.length, 4);
          expect(prep.failedRows[0].rowNumber, 2);
          expect(prep.failedRows[0].reason, contains('Kolom tidak lengkap'));
          expect(prep.failedRows[1].rowNumber, 4);
          expect(prep.failedRows[1].reason, contains('tanggal'));
          expect(prep.failedRows[2].rowNumber, 5);
          expect(prep.failedRows[2].reason, contains('Nominal'));
          expect(prep.failedRows[3].rowNumber, 6);
          expect(prep.failedRows[3].reason, contains('Tujuan transfer'));
        });

    test('Menolak header CSV yang kolomnya tidak lengkap', () {
      const incompleteHeaderCsv = '''
tanggal,jenis,nominal,kategori
2026-11-25,pengeluaran,15000,Makan & Minum
''';

      final prep = service.parseAndValidateCsv(
        csvContent: incompleteHeaderCsv,
        existingActiveTransactions: const [],
        existingSources: sources,
        existingCategories: categories,
      );

      expect(prep.newTransactions, isEmpty);
      expect(prep.failedRows.length, 1);
      expect(prep.failedRows.first.rowNumber, 1);
      expect(prep.failedRows.first.reason, contains('Header kolom tidak lengkap'));
    });
  });
}