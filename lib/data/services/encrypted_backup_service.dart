import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/services/encrypted_backup_crypto.dart';

class EncryptedBackupSummary {
  final String filePath;
  final int totalTables;
  final int totalRecords;

  const EncryptedBackupSummary({
    required this.filePath,
    required this.totalTables,
    required this.totalRecords,
  });
}

class EncryptedRestoreSummary {
  final int restoredTables;
  final int restoredRecords;

  const EncryptedRestoreSummary({
    required this.restoredTables,
    required this.restoredRecords,
  });
}

class EncryptedBackupService {
  final AppDatabase _db;
  final EncryptedBackupCrypto _crypto;

  const EncryptedBackupService(
      this._db, {
        EncryptedBackupCrypto crypto = const EncryptedBackupCrypto(),
      }) : _crypto = crypto;

  Future<Directory> getBackupDirectory({Directory? customDirectory}) async {
    final baseDir = customDirectory ?? await getApplicationDocumentsDirectory();
    final backupDir = Directory('${baseDir.path}/encrypted_backups');
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    return backupDir;
  }

  Future<List<File>> listAvailableBackupFiles({
    Directory? customDirectory,
  }) async {
    final dir = await getBackupDirectory(customDirectory: customDirectory);
    if (!await dir.exists()) return const [];
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.catatuang.bak'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  /// Mengekspor seluruh tabel [AppDatabase] ke berkas `.catatuang.bak` terenkripsi.
  Future<EncryptedBackupSummary> createEncryptedBackup({
    required String password,
    Directory? customDirectory,
  }) async {
    final tablesData = <String, List>{};
    int totalRecords = 0;

    for (final table in _db.allTables) {
    final tableName = table.actualTableName;
    final rows = await _db.customSelect('SELECT * FROM "$tableName"').get();
    final serializedRows = rows
        .map((row) => Map<String, dynamic>.from(row.data))
        .toList(growable: false);
    tablesData[tableName] = serializedRows;
    totalRecords += serializedRows.length;
    }

    final payload = <String, dynamic>{
    'app': 'CatatUang',
    'schemaVersion': _db.schemaVersion,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'tables': tablesData,
    };

    final encryptedContent = _crypto.encryptPayload(
    plainJson: jsonEncode(payload),
    password: password,
    schemaVersion: _db.schemaVersion,
    );

    final dir = await getBackupDirectory(customDirectory: customDirectory);
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final file = File('${dir.path}/catatuang_backup_$stamp.catatuang.bak');
    await file.writeAsString(encryptedContent, flush: true);

    return EncryptedBackupSummary(
    filePath: file.path,
    totalTables: tablesData.length,
    totalRecords: totalRecords,
    );
  }

  /// Memulihkan seluruh database dari berkas `.catatuang.bak` secara atomik.
  Future<EncryptedRestoreSummary> restoreFromEncryptedFile({
    required String filePath,
    required String password,
  }) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const BackupCryptoException('Berkas cadangan tidak ditemukan.');
    }

    final envelopeJson = await file.readAsString();
    final plainJson = _crypto.decryptPayload(
      envelopeJson: envelopeJson,
      password: password,
    );

    final Map<String, dynamic> decoded;
    try {
      final raw = jsonDecode(plainJson);
      if (raw is! Map<String, dynamic> || raw['tables'] is! Map) {
        throw const FormatException('Struktur tabel tidak ditemukan.');
      }
      decoded = raw;
    } catch (_) {
      throw const BackupCryptoException(
        'Struktur data cadangan tidak valid untuk dipulihkan.',
      );
    }

    final schemaVersion = decoded['schemaVersion'];
    if (schemaVersion is int && schemaVersion > _db.schemaVersion) {
      throw BackupCryptoException(
        'Cadangan dibuat oleh versi aplikasi lebih baru (skema v$schemaVersion). Perbarui aplikasi terlebih dahulu.',
      );
    }

    final tablesMap = Map<String, dynamic>.from(decoded['tables'] as Map);
    final knownTables = _db.allTables.toList(growable: false);

    int restoredTables = 0;
    int restoredRecords = 0;

    await _db.customStatement('PRAGMA foreign_keys = OFF');
    try {
      await _db.transaction(() async {
        // 1. Bersihkan tabel dari anak ke induk
        for (final table in knownTables.reversed) {
          await _db.customStatement('DELETE FROM "${table.actualTableName}"');
        }

        // 2. Sisipkan ulang data dari induk ke anak
        for (final table in knownTables) {
          final tableName = table.actualTableName;
          final rawRows = tablesMap[tableName];
          if (rawRows is! List) continue;

          final validColumns =
          table.columnsByName.keys.toSet();
          restoredTables++;

          for (final item in rawRows) {
            if (item is! Map) continue;
            final rowMap = Map<String, dynamic>.from(item);
            final cols = <String>[];
            final values = <Object?>[];

            rowMap.forEach((colName, value) {
              if (validColumns.contains(colName)) {
                cols.add('"$colName"');
                values.add(value);
              }
            });

            if (cols.isEmpty) continue;
            final placeholders =
            List<String>.filled(cols.length, '?').join(', ');
            await _db.customStatement(
              'INSERT INTO "$tableName" (${cols.join(', ')}) VALUES ($placeholders)',
              values,
            );
            restoredRecords++;
          }
        }
      });
    } finally {
      await _db.customStatement('PRAGMA foreign_keys = ON');
    }

    // Segarkan seluruh stream Drift yang sedang dipantau UI
    _db.notifyUpdates({
      for (final table in knownTables) TableUpdate.onTable(table),
    });

    return EncryptedRestoreSummary(
      restoredTables: restoredTables,
      restoredRecords: restoredRecords,
    );
  }
}