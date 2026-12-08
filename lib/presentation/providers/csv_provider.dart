import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/services/csv_file_storage_service.dart';
import 'package:catat_uang/domain/entities/csv_import_result.dart';
import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/csv_transaction_service.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';

class CsvSyncState {
  final bool isProcessing;
  final String? lastExportPath;
  final int? lastExportedCount;
  final List<File> availableFiles;
  final CsvImportResult? lastImportResult;
  final String? statusError;

  const CsvSyncState({
    this.isProcessing = false,
    this.lastExportPath,
    this.lastExportedCount,
    this.availableFiles = const [],
    this.lastImportResult,
    this.statusError,
  });

  CsvSyncState copyWith({
    bool? isProcessing,
    String? lastExportPath,
    int? lastExportedCount,
    List<File>? availableFiles,
    CsvImportResult? lastImportResult,
    bool clearImportResult = false,
    String? statusError,
    bool clearStatusError = false,
  }) {
    return CsvSyncState(
      isProcessing: isProcessing ?? this.isProcessing,
      lastExportPath: lastExportPath ?? this.lastExportPath,
      lastExportedCount: lastExportedCount ?? this.lastExportedCount,
      availableFiles: availableFiles ?? this.availableFiles,
      lastImportResult: clearImportResult
          ? null
          : (lastImportResult ?? this.lastImportResult),
      statusError:
      clearStatusError ? null : (statusError ?? this.statusError),
    );
  }
}

class CsvSyncNotifier extends Notifier<CsvSyncState> {
  final CsvTransactionService _csvService = const CsvTransactionService();
  final CsvFileStorageService _storageService = const CsvFileStorageService();

  @override
  CsvSyncState build() {
    Future.microtask(refreshAvailableFiles);
    return const CsvSyncState();
  }

  Future<void> refreshAvailableFiles() async {
    try {
      final files = await _storageService.listAvailableCsvFiles();
      state = state.copyWith(availableFiles: files);
    } catch (_) {
      // Abaikan jika direktori belum diakses
    }
  }

  Future<bool> exportActiveTransactions() async {
    state = state.copyWith(isProcessing: true, clearStatusError: true);
    try {
      final db = ref.read(appDatabaseProvider);
      final txRows = await db.transactionDao.getAllActiveTransactions();
      final sourceRows = await db.fundingSourceDao.getAllSources();
      final categoryRows = await db.categoryDao.getAllCategories();

      final domainTxs = txRows
          .map(
            (t) => TransactionEntity(
          id: t.id,
          date: t.date,
          amount: t.amount,
          kind: TransactionKind.fromString(t.kind),
          sourceId: t.sourceId,
          targetSourceId: t.targetSourceId,
          categoryId: t.categoryId,
          note: t.note,
          createdAt: t.createdAt,
          deletedAt: t.deletedAt,
        ),
      )
          .toList(growable: false);

      final domainSources = sourceRows
          .map(
            (s) => FundingSourceEntity(
          id: s.id,
          name: s.name,
          type: s.type,
          mode: s.mode,
          initialBalance: s.initialBalance,
          isActive: s.isActive,
        ),
      )
          .toList(growable: false);

      final domainCategories = categoryRows
          .map(
            (c) => CsvCategoryInfo(
          id: c.id,
          name: c.name,
          kind: c.kind,
        ),
      )
          .toList(growable: false);

      final csvString = _csvService.exportToCsv(
        transactions: domainTxs,
        sources: domainSources,
        categories: domainCategories,
      );

      final savedFile = await _storageService.saveExportCsv(csvString);
      final files = await _storageService.listAvailableCsvFiles();

      state = state.copyWith(
        isProcessing: false,
        lastExportPath: savedFile.path,
        lastExportedCount: domainTxs.length,
        availableFiles: files,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isProcessing: false,
        statusError: 'Gagal mengekspor CSV: $e',
      );
      return false;
    }
  }

  Future<CsvImportResult?> importFromFilePath(String filePath) async {
    state = state.copyWith(
      isProcessing: true,
      clearStatusError: true,
      clearImportResult: true,
    );
    try {
      final rawContent = await _storageService.readCsvFromPath(filePath);
      return await importFromRawCsvContent(rawContent);
    } catch (e) {
      final result = CsvImportResult(
        importedCount: 0,
        skippedCount: 0,
        failedRows: [
          CsvRowError(
            rowNumber: 0,
            reason: 'Gagal membaca file CSV: $e',
          ),
        ],
      );
      state = state.copyWith(
        isProcessing: false,
        lastImportResult: result,
      );
      return result;
    }
  }

  Future<CsvImportResult> importFromRawCsvContent(String rawContent) async {
    state = state.copyWith(
      isProcessing: true,
      clearStatusError: true,
      clearImportResult: true,
    );

    try {
      final db = ref.read(appDatabaseProvider);
      final txRows = await db.transactionDao.getAllActiveTransactions();
      final sourceRows = await db.fundingSourceDao.getAllSources();
      final categoryRows = await db.categoryDao.getAllCategories();

      final domainTxs = txRows
          .map(
            (t) => TransactionEntity(
          id: t.id,
          date: t.date,
          amount: t.amount,
          kind: TransactionKind.fromString(t.kind),
          sourceId: t.sourceId,
          targetSourceId: t.targetSourceId,
          categoryId: t.categoryId,
          note: t.note,
          createdAt: t.createdAt,
          deletedAt: t.deletedAt,
        ),
      )
          .toList(growable: false);

      final domainSources = sourceRows
          .map(
            (s) => FundingSourceEntity(
          id: s.id,
          name: s.name,
          type: s.type,
          mode: s.mode,
          initialBalance: s.initialBalance,
          isActive: s.isActive,
        ),
      )
          .toList(growable: false);

      final domainCategories = categoryRows
          .map(
            (c) => CsvCategoryInfo(
          id: c.id,
          name: c.name,
          kind: c.kind,
        ),
      )
          .toList(growable: false);

      final prep = _csvService.parseAndValidateCsv(
        csvContent: rawContent,
        existingActiveTransactions: domainTxs,
        existingSources: domainSources,
        existingCategories: domainCategories,
      );

      final importedCount =
      await db.transactionDao.importTransactionsBatch(prep.newTransactions);

      if (importedCount > 0) {
        ref.invalidate(lastUsedSourceIdProvider);
      }

      final result = CsvImportResult(
        importedCount: importedCount,
        skippedCount: prep.skippedDuplicateCount,
        failedRows: prep.failedRows,
      );

      state = state.copyWith(
        isProcessing: false,
        lastImportResult: result,
      );
      return result;
    } catch (e) {
      final fallbackResult = CsvImportResult(
        importedCount: 0,
        skippedCount: 0,
        failedRows: [
          CsvRowError(
            rowNumber: 0,
            reason: 'Terjadi kesalahan saat mengimpor CSV: $e',
          ),
        ],
      );
      state = state.copyWith(
        isProcessing: false,
        lastImportResult: fallbackResult,
      );
      return fallbackResult;
    }
  }
}

final csvSyncProvider = NotifierProvider<CsvSyncNotifier, CsvSyncState>(
  CsvSyncNotifier.new,
);