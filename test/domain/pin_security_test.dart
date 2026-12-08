import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/services/pin_security_service.dart';

void main() {
  const service = PinSecurityService();

  group('PinSecurityService - Validasi & Hashing PBKDF2-HMAC-SHA256', () {
    test('Menerima PIN angka 4, 5, dan 6 digit serta menolak format tidak valid',
            () {
          expect(service.validatePinFormat('1234').isValid, isTrue);
          expect(service.validatePinFormat('12345').isValid, isTrue);
          expect(service.validatePinFormat('092837').isValid, isTrue);

          expect(service.validatePinFormat('').isValid, isFalse);
          expect(service.validatePinFormat('123').isValid, isFalse);
          expect(service.validatePinFormat('1234567').isValid, isFalse);
          expect(service.validatePinFormat('12ab').isValid, isFalse);
          expect(service.validatePinFormat('12 34').isValid, isFalse);
        });

    test('Menghasilkan hash PBKDF2 dengan salt unik dan memverifikasi PIN benar vs salah',
            () {
          final recordA = service.hashPin(pin: '258014');
          final recordB = service.hashPin(pin: '258014');

          // Salt acak harus membuat hash berbeda meski PIN sama
          expect(recordA.saltHex, isNot(equals(recordB.saltHex)));
          expect(recordA.hashHex, isNot(equals(recordB.hashHex)));
          expect(recordA.hashHex.length, 64); // 256-bit hex
          expect(recordA.pinLength, 6);

          // Verifikasi PIN benar
          expect(
            service.verifyPin(
              inputPin: '258014',
              storedHashHex: recordA.hashHex,
              storedSaltHex: recordA.saltHex,
            ),
            isTrue,
          );

          // Verifikasi PIN salah
          expect(
            service.verifyPin(
              inputPin: '258015',
              storedHashHex: recordA.hashHex,
              storedSaltHex: recordA.saltHex,
            ),
            isFalse,
          );
          expect(
            service.verifyPin(
              inputPin: '123',
              storedHashHex: recordA.hashHex,
              storedSaltHex: recordA.saltHex,
            ),
            isFalse,
          );
        });

    test('Menghasilkan kunci hex 256-bit (64 karakter) yang valid untuk SQLCipher PRAGMA key',
            () {
          final key1 = service.generateDatabaseHexKey();
          final key2 = service.generateDatabaseHexKey();

          expect(key1.length, 64);
          expect(key2.length, 64);
          expect(key1, isNot(equals(key2)));
          expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(key1), isTrue);
        });
  });

  group('AppDatabase - Integritas Skema & Koneksi', () {
    test('Database terinisialisasi dengan kategori bawaan dan dapat menyimpan data',
            () async {
          final db = AppDatabase(NativeDatabase.memory());
          addTearDown(db.close);

          final categories = await db.categoryDao.getAllCategories();
          expect(categories.length, 12);

          final sourceId = await db.fundingSourceDao.insertSource(
            FundingSourcesCompanion.insert(
              name: 'Bank BCA',
              type: 'bank',
              mode: 'detail',
              initialBalance: const Value(2500000),
            ),
          );

          final sources = await db.fundingSourceDao.getAllSources();
          expect(sources.any((s) => s.id == sourceId), isTrue);
        });
  });
}