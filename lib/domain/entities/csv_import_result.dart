import 'package:catat_uang/domain/entities/transaction_entity.dart';

class CsvRowError {
  final int rowNumber; // Nomor baris pada file CSV (1-based, termasuk header)
  final String reason;

  const CsvRowError({
    required this.rowNumber,
    required this.reason,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CsvRowError &&
        other.rowNumber == rowNumber &&
        other.reason == reason;
  }

  @override
  int get hashCode => Object.hash(rowNumber, reason);

  @override
  String toString() => 'Baris $rowNumber: $reason';
}

class ParsedCsvTransaction {
  final DateTime date;
  final TransactionKind kind;
  final int amount; // selalu positif dalam Rupiah (int)
  final String categoryName;
  final String sourceName;
  final String targetSourceName;
  final String? note;

  const ParsedCsvTransaction({
    required this.date,
    required this.kind,
    required this.amount,
    required this.categoryName,
    required this.sourceName,
    required this.targetSourceName,
    this.note,
  });
}

class CsvImportPreparation {
  final List<ParsedCsvTransaction> newTransactions;
  final int skippedDuplicateCount;
  final List<CsvRowError> failedRows;

  const CsvImportPreparation({
    required this.newTransactions,
    required this.skippedDuplicateCount,
    required this.failedRows,
  });
}

class CsvImportResult {
  final int importedCount;
  final int skippedCount;
  final List<CsvRowError> failedRows;

  const CsvImportResult({
    required this.importedCount,
    required this.skippedCount,
    required this.failedRows,
  });

  int get failedCount => failedRows.length;

  bool get hasErrors => failedRows.isNotEmpty;
}