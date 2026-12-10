import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/recurring_transaction_service.dart';

class RecurringTransactionNotifier
    extends AsyncNotifier<List<RecurringTransactionItem>> {
  final RecurringTransactionService _service =
      const RecurringTransactionService();

  @override
  Future<List<RecurringTransactionItem>> build() async {
    return _service.loadItems();
  }

  Future<void> addItem({
    required String title,
    required int amount,
    required TransactionKind kind,
    required int sourceId,
    int? categoryId,
    required String frequency,
    required DateTime nextDueDate,
  }) async {
    final current = state.valueOrNull ?? [];
    final newItem = RecurringTransactionItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      amount: amount,
      kind: kind,
      sourceId: sourceId,
      categoryId: categoryId,
      frequency: frequency,
      nextDueDate: nextDueDate,
      isActive: true,
    );
    final updated = [...current, newItem];
    state = AsyncValue.data(updated);
    await _service.saveItems(updated);
  }

  Future<void> deleteItem(String id) async {
    final current = state.valueOrNull ?? [];
    final updated = current.where((item) => item.id != id).toList();
    state = AsyncValue.data(updated);
    await _service.saveItems(updated);
  }
}

final recurringTransactionProvider = AsyncNotifierProvider<
    RecurringTransactionNotifier, List<RecurringTransactionItem>>(
  RecurringTransactionNotifier.new,
);
