import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:sqlite3/open.dart' as sqlite_open;
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:catat_uang/data/services/pin_storage_service.dart';

class EncryptedDatabaseOpener {
  EncryptedDatabaseOpener._();

  static String? _cachedHexKey;
  static File? _encryptedDbFile;
  static bool _isCipherInitialized = false;

  static bool get isEncryptionReady =>
      _isCipherInitialized && _cachedHexKey != null && _encryptedDbFile != null;

  /// Menyiapkan pustaka SQLCipher, memuat kunci 256-bit dari Android Keystore,
  /// dan memigrasikan database lama (jika ada) ke format terenkripsi SQLCipher.
  static Future<void> initialize() async {
    if (_isCipherInitialized || kIsWeb) return;

    if (Platform.isAndroid) {
      sqlite_open.open.overrideFor(
        sqlite_open.OperatingSystem.android,
        openCipherOnAndroid,
      );
    }

    final hexKey = await PinStorageService.instance.getOrCreateDatabaseHexKey();
    final appDir = await getApplicationDocumentsDirectory();

    final encryptedFile = File('${appDir.path}/catat_uang_encrypted.db');
    final legacyPlainFile = File('${appDir.path}/catat_uang_db.sqlite');

    if (!await encryptedFile.exists() && await legacyPlainFile.exists()) {
      await _migrateLegacyPlainDatabase(
        legacyFile: legacyPlainFile,
        encryptedFile: encryptedFile,
        hexKey: hexKey,
      );
    }

    _cachedHexKey = hexKey;
    _encryptedDbFile = encryptedFile;
    _isCipherInitialized = true;
  }

  /// Memindahkan seluruh tabel & data dari database SQLite biasa ke SQLCipher
  /// melalui `sqlcipher_export` lalu menghapus berkas tidak terenkripsi.
  static Future<void> _migrateLegacyPlainDatabase({
    required File legacyFile,
    required File encryptedFile,
    required String hexKey,
  }) async {
    final legacyDb = sqlite.sqlite3.open(legacyFile.path);
    try {
      final escapedPath = encryptedFile.path.replaceAll("'", "''");
      legacyDb.execute(
        "ATTACH DATABASE '$escapedPath' AS encrypted KEY \"x'$hexKey'\";",
      );
      legacyDb.execute("SELECT sqlcipher_export('encrypted');");
      legacyDb.execute('DETACH DATABASE encrypted;');
    } finally {
      legacyDb.dispose();
    }

    if (await encryptedFile.exists()) {
      await legacyFile.delete();
      final walFile = File('${legacyFile.path}-wal');
      final shmFile = File('${legacyFile.path}-shm');
      if (await walFile.exists()) await walFile.delete();
      if (await shmFile.exists()) await shmFile.delete();
    }
  }

  /// Membuka koneksi Drift `QueryExecutor` yang terenkripsi dengan SQLCipher.
  static QueryExecutor open() {
    final file = _encryptedDbFile;
    final hexKey = _cachedHexKey;

    if (file == null || hexKey == null) {
      return LazyDatabase(() async {
        await initialize();
        return _createNativeDatabase(_encryptedDbFile!, _cachedHexKey!);
      });
    }

    return _createNativeDatabase(file, hexKey);
  }

  static QueryExecutor _createNativeDatabase(File file, String hexKey) {
    return NativeDatabase.createInBackground(
      file,
      isolateSetup: () async {
        if (Platform.isAndroid) {
          await applyWorkaroundToOpenSqlCipherOnOldAndroidVersions();
          sqlite_open.open.overrideFor(
            sqlite_open.OperatingSystem.android,
            openCipherOnAndroid,
          );
        }
      },
      setup: (rawDb) {
        rawDb.execute("PRAGMA key = \"x'$hexKey'\";");
      },
    );
  }
}