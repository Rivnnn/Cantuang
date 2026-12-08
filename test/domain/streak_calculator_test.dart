import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/streak_calculator.dart';

TransactionEntity _tx(DateTime date, {bool isDeleted = false}) {
  return TransactionEntity(
    id: 1,
    date: date,
    amount: 25000,
    kind: TransactionKind.expense,
    sourceId: 1,
    categoryId: 1,
    deletedAt: isDeleted ? DateTime(2026, 11, 25, 21, 0) : null,
  );
}

void main() {
  const calculator = StreakCalculator();

  group('StreakCalculator - Streak Harian & 1 Hari Jeda Maaf Otomatis', () {
    test('Mengembalikan streak 0 saat belum ada transaksi aktif', () {
      final result = calculator.hitungStreak(
        transactions: [
          _tx(DateTime(2026, 11, 25), isDeleted: true),
        ],
        hariIni: DateTime(2026, 11, 25),
      );

      expect(result.currentStreak, 0);
      expect(result.longestStreak, 0);
      expect(result.recordedToday, isFalse);
      expect(result.isGraceDayUsedToday, isFalse);
    });

    test('Menghitung streak beruntun normal dan menggabungkan transaksi di hari yang sama',
            () {
          final hariIni = DateTime(2026, 11, 25);
          final result = calculator.hitungStreak(
            transactions: [
              _tx(DateTime(2026, 11, 23, 9, 0)),
              _tx(DateTime(2026, 11, 24, 12, 30)),
              _tx(DateTime(2026, 11, 25, 8, 15)),
              _tx(DateTime(2026, 11, 25, 19, 45)), // hari sama tidak dihitung ganda
            ],
            hariIni: hariIni,
          );

          expect(result.currentStreak, 3);
          expect(result.longestStreak, 3);
          expect(result.recordedToday, isTrue);
          expect(result.isGraceDayUsedToday, isFalse);
          expect(result.totalActiveDays, 3);
        });

    test('1 hari jeda maaf otomatis menjaga streak tetap utuh saat terlewat 1 hari di tengah',
            () {
          // Catat 22 Nov, bolos 23 Nov (1 hari), catat lagi 24 Nov dan 25 Nov
          final hariIni = DateTime(2026, 11, 25);
          final result = calculator.hitungStreak(
            transactions: [
              _tx(DateTime(2026, 11, 22)),
              _tx(DateTime(2026, 11, 24)),
              _tx(DateTime(2026, 11, 25)),
            ],
            hariIni: hariIni,
          );

          expect(result.currentStreak, 3);
          expect(result.longestStreak, 3);
          expect(result.recordedToday, isTrue);
          expect(result.graceDaysUsedInCurrentStreak, 1);
        });

    test('1 hari jeda maaf otomatis aktif jika kemarin terlewat dan hari ini belum mencatat',
            () {
          // Catat 22 Nov & 23 Nov, bolos 24 Nov (kemarin), sekarang 25 Nov
          final hariIni = DateTime(2026, 11, 25);
          final result = calculator.hitungStreak(
            transactions: [
              _tx(DateTime(2026, 11, 22)),
              _tx(DateTime(2026, 11, 23)),
            ],
            hariIni: hariIni,
          );

          expect(result.currentStreak, 2);
          expect(result.longestStreak, 2);
          expect(result.recordedToday, isFalse);
          expect(result.isGraceDayUsedToday, isTrue);
          expect(result.graceDaysUsedInCurrentStreak, 1);
        });

    test('Streak terputus menjadi 0 jika absen 2 hari berturut-turut, namun rekor terpanjang tetap tersimpan',
            () {
          // Catat 20, 21, 22 Nov (rekor 3 hari), lalu bolos 23 & 24 Nov; sekarang 25 Nov
          final hariIni = DateTime(2026, 11, 25);
          final result = calculator.hitungStreak(
            transactions: [
              _tx(DateTime(2026, 11, 20)),
              _tx(DateTime(2026, 11, 21)),
              _tx(DateTime(2026, 11, 22)),
            ],
            hariIni: hariIni,
          );

          expect(result.currentStreak, 0);
          expect(result.longestStreak, 3);
          expect(result.recordedToday, isFalse);
          expect(result.isGraceDayUsedToday, isFalse);
        });
  });
}