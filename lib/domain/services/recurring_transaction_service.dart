import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';

class RecurringTransactionItem {
  final String id;
  final String title;
  final int amount;
  final TransactionKind kind;
  final int sourceId;
  final int? categoryId;
  final String frequency; // 'daily', 'weekly', 'monthly'
  final DateTime nextDueDate;
  final bool isActive;

  const RecurringTransactionItem({
    required this.id,
    required this.title,
    required this.amount,
    required this.kind,
    required this.sourceId,
    this.categoryId,
    this.frequency = 'monthly',
    required this.nextDueDate,
    this.isActive = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'amount': amount,
        'kind': kind.toDbString(),
        'sourceId': sourceId,
        'categoryId': categoryId,
        'frequency': frequency,
        'nextDueDate': nextDueDate.toIso8601String(),
        'isActive': isActive,
      };

  factory RecurringTransactionItem.fromJson(Map<String, dynamic> json) {
    return RecurringTransactionItem(
      id: json['id'] as String,
      title: json['title'] as String,
      amount: json['amount'] as int,
      kind: TransactionKind.fromString(json['kind'] as String),
      sourceId: json['sourceId'] as int,
      categoryId: json['categoryId'] as int?,
      frequency: json['frequency'] as String? ?? 'monthly',
      nextDueDate: DateTime.parse(json['nextDueDate'] as String),
      isActive: json['isActive'] as bool? ?? true,
    );
  }
}

class RecurringTransactionService {
  const RecurringTransactionService();

  Future<File> _getFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/cantuang_recurring_transactions.json');
  }

  Future<List<RecurringTransactionItem>> loadItems() async {
    try {
      final file = await _getFile();
      if (!await file.exists()) return [];
      final raw = await file.readAsString();
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((item) => RecurringTransactionItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveItems(List<RecurringTransactionItem> items) async {
    try {
      final file = await _getFile();
      final raw = jsonEncode(items.map((i) => i.toJson()).toList());
      await file.writeAsString(raw, flush: true);
    } catch (_) {}
  }
}
