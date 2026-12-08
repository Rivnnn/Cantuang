import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/services/encrypted_backup_service.dart';
import 'package:catat_uang/domain/services/encrypted_backup_crypto.dart';

void main() {
  const crypto = EncryptedBackupCrypto();

  group('EncryptedBackupCrypto - Encrypt-then-MAC', () {
    test('Berhasil mengenkripsi dan mendekripsi JSON dengan kata sandi yang benar',
            () {
          const sampleJson = '{"app":"CatatUang","total":1500000}';
          const password = 'rahasia_kuat_2026';

          final encrypted = crypto.encryptPayload(
            plainJson: sampleJson,
            password: password,
          );

          final envelope = jsonDecode(encrypted) as Map<String, dynamic>;
          expect(envelope['magic'], EncryptedBackupCrypto.magicHeader);
          expect(encrypted.contains('1500000'), isFalse);

          final decrypted = crypto.decryptPayload(
            envelopeJson: encrypted,
            password: password,
          );
          expect(decrypted, sampleJson);
        });

    test('Menolak kata sandi terlalu pendek, kata sandi salah, dan berkas termodifikasi',
            () {
          expect(
                () => crypto.encryptPayload(plainJson: '{}', password: '12345'),
            throwsA(isA<BackupCryptoException>()),
          );

          final encrypted = crypto.encryptPayload(
            plainJson: '{"secret":42}',
            password: 'sandi_benar_99',
          );

          // Kata sandi salah
          expect(
                () => crypto.decryptPayload(
              envelopeJson: encrypted,
              password: 'sandi_salah_99',
            ),
            throwsA(isA<BackupCryptoException>()),
          );

          // Modifikasi ciphertext (tampering) harus terdeteksi oleh HMAC
          final tamperedMap = jsonDecode(encrypted) as Map<String, dynamic>;
          final origCipher = tamperedMap['ciphertextBase64'] as String;
          final flippedFirstChar = origCipher.startsWith('A') ? 'B' : 'A';
          tamperedMap['ciphertextBase64'] =
          '$flippedFirstChar${origCipher.substring(1)}';

          expect(
                () => crypto.decryptPayload(
              envelopeJson: jsonEncode(tamperedMap),
              password: 'sandi_benar_99',
            ),
            throwsA(isA<BackupCryptoException>()),
          );
        });
  });

  group('EncryptedBackupService - Roundtrip Database Lengkap', () {
    test('Mencadangkan seluruh tabel dan memulihkannya ke database lain secara utuh',
            () async {
          final tempDir = await Directory.systemTemp.createTemp('catatuang_bak_');
          addTearDown(() => tempDir.delete(recursive: true));

          final sourceDb = AppDatabase(NativeDatabase.memory());
          addTearDown(sourceDb.close);

          final bcaId = await sourceDb.fundingSourceDao.insertSource(
            FundingSourcesCompanion.insert(
              name: 'Bank BCA',
              type: 'bank',
              mode: 'detail',
              initialBalance: const Value(4500000),
            ),
          );
          final categories = await sourceDb.categoryDao.getAllCategories();
          final gajiId = categories.firstWhere((c) => c.name == 'Gaji').id;

          await sourceDb.transactionDao.insertTransaction(
            TransactionsCompanion.insert(
              date: DateTime(2026, 11, 25),
              amount: 8000000,
              kind: 'income',
              sourceId: bcaId,
              categoryId: Value(gajiId),
              note: const Value('Gaji November 2026'),
            ),
          );

          final backupService = EncryptedBackupService(sourceDb);
          final backupSummary = await backupService.createEncryptedBackup(
            password: 'password_backup_2026',
            customDirectory: tempDir,
          );

          expect(await File(backupSummary.filePath).exists(), isTrue);
          expect(backupSummary.totalTables, 8);
          expect(backupSummary.totalRecords, greaterThanOrEqualTo(14));

          // Pulihkan ke database baru yang berbeda
          final targetDb = AppDatabase(NativeDatabase.memory());
          addTearDown(targetDb.close);

          final restoreService = EncryptedBackupService(targetDb);
          final restoreSummary = await restoreService.restoreFromEncryptedFile(
            filePath: backupSummary.filePath,
            password: 'password_backup_2026',
          );

          expect(restoreSummary.restoredTables, 8);
          final restoredSources = await targetDb.fundingSourceDao.getAllSources();
          expect(restoredSources.length, 1);
          expect(restoredSources.first.name, 'Bank BCA');
          expect(restoredSources.first.initialBalance, 4500000);

          final restoredTxs =
          await targetDb.transactionDao.getAllActiveTransactions();
          expect(restoredTxs.length, 1);
          expect(restoredTxs.first.amount, 8000000);
          expect(restoredTxs.first.note, 'Gaji November 2026');
        });
  });
}