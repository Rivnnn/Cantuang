import 'package:csv/csv.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/domain/entities/csv_import_result.dart';
import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';

class CsvCategoryInfo {
  final int id;
  final String name;
  final String kind;

  const CsvCategoryInfo({
    required this.id,
    required this.name,
    required this.kind,
  });
}

class CsvTransactionService {
  const CsvTransactionService();

  static const List<String> expectedHeaders = [
    'tanggal',
    'jenis',
    'nominal',
    'kategori',
    'sumber dana',
    'tujuan transfer',
    'catatan',
  ];

  /// Mengekspor seluruh transaksi aktif (`deletedAt == null`) menjadi teks CSV
  /// dengan kolom wajib: tanggal, jenis, nominal, kategori, sumber dana, tujuan transfer, catatan.
  String exportToCsv({
    required List<TransactionEntity> transactions,
    required List<FundingSourceEntity> sources,
    required List<CsvCategoryInfo> categories,
  }) {
    final sourceNameById = <int, String>{
      for (final s in sources) s.id: s.name,
    };
    final categoryNameById = <int, String>{
      for (final c in categories) c.id: c.name,
    };

    final rows = <List<dynamic>>[
      List<String>.from(expectedHeaders),
    ];

    for (final tx in transactions) {
      if (tx.isDeleted) continue;

      final dateStr = _formatIsoDate(tx.date);
      final kindStr = _kindToIndonesian(tx.kind);
      final sourceName = sourceNameById[tx.sourceId] ?? 'Sumber #${tx.sourceId}';
      final targetName = tx.kind == TransactionKind.transfer &&
          tx.targetSourceId != null
          ? (sourceNameById[tx.targetSourceId!] ??
          'Sumber #${tx.targetSourceId}')
          : '';
      final categoryName = tx.kind == TransactionKind.transfer
          ? ''
          : (tx.categoryId != null
          ? (categoryNameById[tx.categoryId!] ?? '')
          : '');
      final noteStr = tx.note ?? '';

      rows.add(<dynamic>[
        dateStr,
        kindStr,
        tx.amount, // bilangan bulat int Rupiah
        categoryName,
        sourceName,
        targetName,
        noteStr,
      ]);
    }

    return const ListToCsvConverter(eol: '\n').convert(rows);
  }

  /// Mem-parsing dan memvalidasi konten CSV, mendeteksi file rusak/kolom tidak lengkap,
  /// serta menyaring transaksi duplikat terhadap data aktif yang sudah ada.
  CsvImportPreparation parseAndValidateCsv({
    required String csvContent,
    required List<TransactionEntity> existingActiveTransactions,
    required List<FundingSourceEntity> existingSources,
    required List<CsvCategoryInfo> existingCategories,
  }) {
    final normalizedContent =
    csvContent.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    if (normalizedContent.trim().isEmpty) {
      return const CsvImportPreparation(
        newTransactions: [],
        skippedDuplicateCount: 0,
        failedRows: [
          CsvRowError(
            rowNumber: 0,
            reason: 'File CSV kosong atau tidak memiliki isi.',
          ),
        ],
      );
    }

    // Deteksi karakter biner / file rusak non-UTF8
    if (normalizedContent.contains('\u0000') ||
        normalizedContent.contains('\uFFFD')) {
      return const CsvImportPreparation(
        newTransactions: [],
        skippedDuplicateCount: 0,
        failedRows: [
          CsvRowError(
            rowNumber: 0,
            reason: 'File CSV rusak atau bukan berkas teks UTF-8 yang valid.',
          ),
        ],
      );
    }

    // Deteksi tanda kutip ganda yang tidak tertutup (corrupt CSV)
    final quoteCount = '"'.allMatches(normalizedContent).length;
    if (quoteCount.isOdd) {
      return const CsvImportPreparation(
        newTransactions: [],
        skippedDuplicateCount: 0,
        failedRows: [
          CsvRowError(
            rowNumber: 0,
            reason:
            'File CSV rusak: terdapat tanda kutip ganda (") yang tidak tertutup.',
          ),
        ],
      );
    }

    final List<List<dynamic>> rawRows;
    try {
      rawRows = const CsvToListConverter(
        eol: '\n',
        shouldParseNumbers: false,
      ).convert(normalizedContent);
    } catch (e) {
      return CsvImportPreparation(
        newTransactions: const [],
        skippedDuplicateCount: 0,
        failedRows: [
          CsvRowError(
            rowNumber: 0,
            reason: 'Struktur file CSV rusak dan tidak dapat dibaca ($e).',
          ),
        ],
      );
    }

    // Hapus baris benar-benar kosong di akhir file
    final rows = rawRows
        .where(
          (r) =>
      r.isNotEmpty &&
          !(r.length == 1 && r.first.toString().trim().isEmpty),
    )
        .toList();

    if (rows.isEmpty) {
      return const CsvImportPreparation(
        newTransactions: [],
        skippedDuplicateCount: 0,
        failedRows: [
          CsvRowError(
            rowNumber: 0,
            reason: 'File CSV tidak berisi baris data.',
          ),
        ],
      );
    }

    // Validasi baris header
    final firstRowNormalized =
    rows.first.map((cell) => cell.toString().trim().toLowerCase()).toList();
    final hasHeaderRow = firstRowNormalized.contains('tanggal') ||
        firstRowNormalized.contains('nominal') ||
        firstRowNormalized.contains('jenis');

    int startIndex = 0;
    if (hasHeaderRow) {
      if (firstRowNormalized.length < expectedHeaders.length) {
        return CsvImportPreparation(
          newTransactions: const [],
          skippedDuplicateCount: 0,
          failedRows: [
            CsvRowError(
              rowNumber: 1,
              reason:
              'Header kolom tidak lengkap (${firstRowNormalized.length} dari 7 kolom wajib).',
            ),
          ],
        );
      }

      for (int col = 0; col < expectedHeaders.length; col++) {
        if (firstRowNormalized[col] != expectedHeaders[col]) {
          return CsvImportPreparation(
            newTransactions: const [],
            skippedDuplicateCount: 0,
            failedRows: [
              CsvRowError(
                rowNumber: 1,
                reason:
                'Nama kolom ke-${col + 1} tidak sesuai: ditemukan "${firstRowNormalized[col]}", seharusnya "${expectedHeaders[col]}".',
              ),
            ],
          );
        }
      }
      startIndex = 1;
    }

    if (startIndex >= rows.length) {
      return const CsvImportPreparation(
        newTransactions: [],
        skippedDuplicateCount: 0,
        failedRows: [
          CsvRowError(
            rowNumber: 0,
            reason: 'File CSV hanya berisi header tanpa baris transaksi.',
          ),
        ],
      );
    }

    // Bangun peta frekuensi tanda tangan transaksi aktif yang sudah ada di DB
    final sourceNameById = <int, String>{
      for (final s in existingSources) s.id: s.name,
    };
    final categoryNameById = <int, String>{
      for (final c in existingCategories) c.id: c.name,
    };

    final existingSignatureCounts = <String, int>{};
    for (final tx in existingActiveTransactions) {
      if (tx.isDeleted) continue;
      final sourceName = sourceNameById[tx.sourceId] ?? '';
      final targetName = tx.kind == TransactionKind.transfer &&
          tx.targetSourceId != null
          ? (sourceNameById[tx.targetSourceId!] ?? '')
          : '';
      final categoryName = tx.kind == TransactionKind.transfer
          ? ''
          : (tx.categoryId != null
          ? (categoryNameById[tx.categoryId!] ?? '')
          : '');

      final sig = _buildSignature(
        date: tx.date,
        kind: tx.kind,
        amount: tx.amount,
        categoryName: categoryName,
        sourceName: sourceName,
        targetSourceName: targetName,
        note: tx.note,
      );
      existingSignatureCounts[sig] = (existingSignatureCounts[sig] ?? 0) + 1;
    }

    final newTransactions = <ParsedCsvTransaction>[];
    final failedRows = <CsvRowError>[];
    int skippedDuplicates = 0;

    for (int i = startIndex; i < rows.length; i++) {
      final rowNumber = i + 1;
      final row = rows[i];

      if (row.length < expectedHeaders.length) {
        failedRows.add(
          CsvRowError(
            rowNumber: rowNumber,
            reason:
            'Kolom tidak lengkap (ditemukan ${row.length} dari 7 kolom wajib).',
          ),
        );
        continue;
      }

      if (row.length > expectedHeaders.length) {
        failedRows.add(
          CsvRowError(
            rowNumber: rowNumber,
            reason:
            'Jumlah kolom berlebih (ditemukan ${row.length} kolom, seharusnya 7 kolom).',
          ),
        );
        continue;
      }

      final rawDate = row[0].toString().trim();
      final rawKind = row[1].toString().trim();
      final rawAmount = row[2].toString().trim();
      final rawCategory = row[3].toString().trim();
      final rawSource = row[4].toString().trim();
      final rawTarget = row[5].toString().trim();
      final rawNote = row[6].toString().trim();

      // 1. Validasi tanggal (YYYY-MM-DD)
      final parsedDate = _parseStrictIsoDate(rawDate);
      if (parsedDate == null) {
        failedRows.add(
          CsvRowError(
            rowNumber: rowNumber,
            reason:
            'Format tanggal tidak valid ("$rawDate"), gunakan YYYY-MM-DD.',
          ),
        );
        continue;
      }

      // 2. Validasi jenis transaksi
      final TransactionKind parsedKind;
      try {
        parsedKind = TransactionKind.fromString(rawKind);
      } catch (_) {
        failedRows.add(
          CsvRowError(
            rowNumber: rowNumber,
            reason: 'Jenis transaksi tidak dikenal ("$rawKind").',
          ),
        );
        continue;
      }

      // 3. Validasi nominal bulat Rupiah (int > 0, tanpa desimal)
      final parsedAmount = _parseStrictIntegerRupiah(rawAmount);
      if (parsedAmount == null || parsedAmount <= 0) {
        failedRows.add(
          CsvRowError(
            rowNumber: rowNumber,
            reason:
            'Nominal tidak valid ("$rawAmount"), harus bilangan bulat Rupiah > 0.',
          ),
        );
        continue;
      }

      // 4. Validasi sumber dana asal
      if (rawSource.isEmpty) {
        failedRows.add(
          CsvRowError(
            rowNumber: rowNumber,
            reason: 'Kolom sumber dana wajib diisi.',
          ),
        );
        continue;
      }

      // 5. Validasi kategori vs tujuan transfer
      String resolvedCategory = rawCategory;
      String resolvedTarget = '';

      if (parsedKind == TransactionKind.transfer) {
        resolvedCategory = '';
        if (rawTarget.isEmpty) {
          failedRows.add(
            CsvRowError(
              rowNumber: rowNumber,
              reason: 'Tujuan transfer wajib diisi untuk transaksi transfer.',
            ),
          );
          continue;
        }
        if (rawTarget.toLowerCase() == rawSource.toLowerCase()) {
          failedRows.add(
            CsvRowError(
              rowNumber: rowNumber,
              reason: 'Sumber dana asal dan tujuan transfer tidak boleh sama.',
            ),
          );
          continue;
        }
        resolvedTarget = rawTarget;
      } else if (parsedKind == TransactionKind.adjustment) {
        if (resolvedCategory.isEmpty) {
          resolvedCategory = 'Tidak tercatat';
        }
      } else {
        if (resolvedCategory.isEmpty) {
          failedRows.add(
            CsvRowError(
              rowNumber: rowNumber,
              reason:
              'Kategori wajib diisi untuk transaksi ${_kindToIndonesian(parsedKind)}.',
            ),
          );
          continue;
        }
      }

      String? normalizedNote = rawNote.isEmpty ? null : rawNote;
      if (parsedKind == TransactionKind.adjustment &&
          (normalizedNote == null ||
              (!normalizedNote.startsWith(
                TransactionEntity.positiveAdjustmentPrefix,
              ) &&
                  !normalizedNote.startsWith(
                    TransactionEntity.negativeAdjustmentPrefix,
                  )))) {
        normalizedNote = TransactionEntity.formatAdjustmentNote(
          isPositive: true,
          customNote: normalizedNote,
        );
      }

      // 6. Cek duplikat berdasarkan tanda tangan & frekuensi
      final signature = _buildSignature(
        date: parsedDate,
        kind: parsedKind,
        amount: parsedAmount,
        categoryName: resolvedCategory,
        sourceName: rawSource,
        targetSourceName: resolvedTarget,
        note: normalizedNote,
      );

      final existingQuota = existingSignatureCounts[signature] ?? 0;
      if (existingQuota > 0) {
        existingSignatureCounts[signature] = existingQuota - 1;
        skippedDuplicates++;
        continue;
      }

      newTransactions.add(
        ParsedCsvTransaction(
          date: parsedDate,
          kind: parsedKind,
          amount: parsedAmount,
          categoryName: resolvedCategory,
          sourceName: rawSource,
          targetSourceName: resolvedTarget,
          note: normalizedNote,
        ),
      );
    }

    return CsvImportPreparation(
      newTransactions: newTransactions,
      skippedDuplicateCount: skippedDuplicates,
      failedRows: failedRows,
    );
  }

  static String _buildSignature({
    required DateTime date,
    required TransactionKind kind,
    required int amount,
    required String categoryName,
    required String sourceName,
    required String targetSourceName,
    required String? note,
  }) {
    final datePart = _formatIsoDate(date);
    final kindPart = kind.toDbString();
    final catPart = kind == TransactionKind.transfer
        ? ''
        : categoryName.trim().toLowerCase();
    final srcPart = sourceName.trim().toLowerCase();
    final tgtPart = kind == TransactionKind.transfer
        ? targetSourceName.trim().toLowerCase()
        : '';
    final notePart = (note ?? '').trim().toLowerCase();

    return '$datePart|$kindPart|$amount|$catPart|$srcPart|$tgtPart|$notePart';
  }

  static String _formatIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? _parseStrictIsoDate(String input) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(input);
    if (match == null) return null;

    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);

    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return null;
    }
    return parsed;
  }

  static int? _parseStrictIntegerRupiah(String input) {
    if (input.isEmpty) return null;
    // Tolak tanda minus atau koma desimal
    if (input.contains('-') || input.contains(',')) return null;

    var cleaned = input.replaceAll(RegExp(r'^[Rr][Pp]\s*'), '').trim();

    if (cleaned.contains('.')) {
      // Titik hanya valid sebagai pemisah ribuan: 1.000, 25.000, 1.250.000
      if (!RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(cleaned)) return null;
      cleaned = cleaned.replaceAll('.', '');
    }

    if (!RegExp(r'^\d+$').hasMatch(cleaned)) return null;
    final parsed = int.tryParse(cleaned);
    if (parsed == null || parsed <= 0 || parsed > RupiahFormatter.maxAmount) {
      return null;
    }
    return parsed;
  }

  static String _kindToIndonesian(TransactionKind kind) {
    switch (kind) {
      case TransactionKind.income:
        return 'pemasukan';
      case TransactionKind.expense:
        return 'pengeluaran';
      case TransactionKind.transfer:
        return 'transfer';
      case TransactionKind.adjustment:
        return 'penyesuaian';
    }
  }
}