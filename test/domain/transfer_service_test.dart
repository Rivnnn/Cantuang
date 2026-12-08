import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/domain/entities/funding_source_entity.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/balance_calculator.dart';
import 'package:catat_uang/domain/services/transfer_service.dart';

void main() {
  const transferService = TransferService();
  const balanceCalculator = BalanceCalculator();

  const bca = FundingSourceEntity(
    id: 1,
    name: 'Bank BCA',
    type: 'bank',
    mode: 'detail',
    initialBalance: 5000000,
    isActive: true,
  );

  const gopay = FundingSourceEntity(
    id: 2,
    name: 'GoPay',
    type: 'ewallet',
    mode: 'detail',
    initialBalance: 500000,
    isActive: true,
  );

  const inactiveBank = FundingSourceEntity(
    id: 3,
    name: 'Bank Lama',
    type: 'bank',
    mode: 'detail',
    initialBalance: 1000000,
    isActive: false,
  );

  group('TransferService - Transfer Antar Sumber Dana & Biaya Admin', () {
    test('Transfer tanpa biaya admin tidak mengubah total uang', () {
      final plan = transferService.prepareTransfer(
        source: bca,
        target: gopay,
        amount: 1000000,
        adminFee: 0,
        date: DateTime(2026, 11, 25),
        note: 'Top up GoPay',
      );

      expect(plan.transferTransaction.kind, TransactionKind.transfer);
      expect(plan.transferTransaction.amount, 1000000);
      expect(plan.adminFeeTransaction, isNull);

      final txs = [plan.transferTransaction];
      final sources = [bca, gopay];

      expect(
        balanceCalculator.saldoSumberDana(
          sourceId: bca.id,
          sources: sources,
          transactions: txs,
        ),
        4000000,
      );
      expect(
        balanceCalculator.saldoSumberDana(
          sourceId: gopay.id,
          sources: sources,
          transactions: txs,
        ),
        1500000,
      );
      expect(
        balanceCalculator.totalUang(sources: sources, transactions: txs),
        5500000,
      );
    });

    test('Transfer dengan biaya admin mencatat pengeluaran terpisah dan mengurangi total uang sebesar biaya admin',
            () {
          final plan = transferService.prepareTransfer(
            source: bca,
            target: gopay,
            amount: 1000000,
            adminFee: 6500,
            adminFeeCategoryId: 8,
            date: DateTime(2026, 11, 25),
          );

          expect(plan.adminFeeTransaction, isNotNull);
          expect(plan.adminFeeTransaction!.kind, TransactionKind.expense);
          expect(plan.adminFeeTransaction!.amount, 6500);
          expect(plan.adminFeeTransaction!.sourceId, bca.id);
          expect(plan.adminFeeTransaction!.categoryId, 8);

          final txs = [plan.transferTransaction, plan.adminFeeTransaction!];
          final sources = [bca, gopay];

          expect(
            balanceCalculator.saldoSumberDana(
              sourceId: bca.id,
              sources: sources,
              transactions: txs,
            ),
            3993500, // 5.000.000 - 1.000.000 - 6.500
          );
          expect(
            balanceCalculator.saldoSumberDana(
              sourceId: gopay.id,
              sources: sources,
              transactions: txs,
            ),
            1500000,
          );
          expect(
            balanceCalculator.totalUang(sources: sources, transactions: txs),
            5493500, // 5.500.000 - 6.500
          );
        });

    test('Menolak transfer jika sumber dana asal dan tujuan sama atau nominal <= 0 atau nonaktif',
            () {
          expect(
                () => transferService.prepareTransfer(
              source: bca,
              target: bca,
              amount: 100000,
              date: DateTime(2026, 11, 25),
            ),
            throwsArgumentError,
          );

          expect(
                () => transferService.prepareTransfer(
              source: bca,
              target: gopay,
              amount: 0,
              date: DateTime(2026, 11, 25),
            ),
            throwsArgumentError,
          );

          expect(
                () => transferService.prepareTransfer(
              source: bca,
              target: inactiveBank,
              amount: 100000,
              date: DateTime(2026, 11, 25),
            ),
            throwsStateError,
          );
        });
  });
}