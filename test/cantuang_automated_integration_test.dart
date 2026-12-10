import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/domain/entities/budget_models.dart';
import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/goal_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/balance_calculator.dart';
import 'package:catat_uang/domain/services/goal_budget_calculator.dart';
import 'package:catat_uang/domain/services/pin_security_service.dart';
import 'package:catat_uang/domain/services/recurring_transaction_service.dart';
import 'package:catat_uang/domain/services/streak_calculator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Aplikasi Cantuang - Automated System & Logic Integration Test Suite', () {
    test('1. Pengujian RupiahFormatter', () {
      expect(RupiahFormatter.format(0), 'Rp0');
      expect(RupiahFormatter.format(150000), 'Rp150.000');
      expect(RupiahFormatter.format(-50000), '-Rp50.000');
      expect(RupiahFormatter.appendDigits(10, '0'), 100);
      expect(RupiahFormatter.appendDigits(10, '000'), 10000);
      expect(RupiahFormatter.backspace(100), 10);
      expect(RupiahFormatter.parseDigitsOnly('Rp1.250.000'), 1250000);
    });

    test('2. Pengujian BalanceCalculator', () {
      const calculator = BalanceCalculator();
      final now = DateTime.now();

      final sources = [
        const FundingSourceEntity(
          id: 1,
          name: 'BCA Utama',
          type: 'bank',
          mode: 'detail',
          initialBalance: 1000000,
        ),
      ];

      final transactions = [
        TransactionEntity(
          id: 1,
          date: now,
          amount: 5000000,
          kind: TransactionKind.income,
          sourceId: 1,
        ),
        TransactionEntity(
          id: 2,
          date: now,
          amount: 150000,
          kind: TransactionKind.expense,
          sourceId: 1,
          categoryId: 1,
        ),
      ];

      final total = calculator.totalUang(
        sources: sources,
        transactions: transactions,
      );

      expect(total, 5850000);
    });

    test('3. Pengujian GoalBudgetCalculator & Priority Sorting', () {
      const calculator = GoalBudgetCalculator();
      final now = DateTime(2026, 1, 1);
      final deadline = DateTime(2026, 11, 1);

      final goalEmergency = GoalEntity(
        id: 1,
        name: 'Dana Darurat',
        targetAmount: 10000000,
        collectedAmount: 2000000,
        deadline: deadline,
        priority: 1,
        isEmergencyFund: true,
        createdAt: now,
      );

      final goalHoliday = GoalEntity(
        id: 2,
        name: 'Liburan',
        targetAmount: 5000000,
        collectedAmount: 1000000,
        deadline: deadline,
        priority: 2,
        isEmergencyFund: false,
        createdAt: now,
      );

      final sorted = calculator.urutkanPrioritasTujuan([goalHoliday, goalEmergency]);
      expect(sorted.first.name, 'Dana Darurat');

      final feasibility = calculator.cekKelayakan(
        daftarTujuan: [goalEmergency, goalHoliday],
        pemasukanAcuan: 10000000,
        persenKebutuhan: 50,
        hariIni: now,
      );

      expect(feasibility.isFeasible, isTrue);
    });

    test('4. Pengujian StreakCalculator', () {
      const calculator = StreakCalculator();
      final today = DateTime(2026, 11, 25);
      final yesterday = DateTime(2026, 11, 24);

      final transactions = [
        TransactionEntity(
          id: 1,
          date: yesterday,
          amount: 25000,
          kind: TransactionKind.expense,
          sourceId: 1,
        ),
        TransactionEntity(
          id: 2,
          date: today,
          amount: 15000,
          kind: TransactionKind.expense,
          sourceId: 1,
        ),
      ];

      final streak = calculator.hitungStreak(
        transactions: transactions,
        hariIni: today,
      );

      expect(streak.currentStreak, 2);
      expect(streak.recordedToday, isTrue);
    });

    test('5. Pengujian PinSecurityService', () {
      const service = PinSecurityService();
      const pin = '123456';
      final salt = service.generateRandomSaltHex();
      final hashRecord = service.hashPin(pin: pin, customSaltHex: salt);

      expect(
        service.verifyPin(
          inputPin: pin,
          storedHashHex: hashRecord.hashHex,
          storedSaltHex: salt,
        ),
        isTrue,
      );
      expect(
        service.verifyPin(
          inputPin: '000000',
          storedHashHex: hashRecord.hashHex,
          storedSaltHex: salt,
        ),
        isFalse,
      );
    });

    test('6. Pengujian RecurringTransactionItem JSON', () {
      final item = RecurringTransactionItem(
        id: '123',
        title: 'Internet Bulanan',
        amount: 350000,
        kind: TransactionKind.expense,
        sourceId: 1,
        frequency: 'monthly',
        nextDueDate: DateTime(2026, 12, 1),
      );

      final json = item.toJson();
      final restored = RecurringTransactionItem.fromJson(json);

      expect(restored.id, '123');
      expect(restored.title, 'Internet Bulanan');
      expect(restored.amount, 350000);
      expect(restored.kind, TransactionKind.expense);
    });
  });
}
