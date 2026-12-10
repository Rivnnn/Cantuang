import 'package:drift/drift.dart';

class FundingSources extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get type => text()(); // bank, ewallet, tunai, lainnya
  TextColumn get mode => text()(); // detail atau pantau
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get kind => text()(); // income atau expense
  TextColumn get icon => text()();
  IntColumn get usageCount => integer().withDefault(const Constant(0))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  IntColumn get budgetLimit => integer().withDefault(const Constant(0))();
}

@TableIndex(name: 'idx_transactions_date', columns: {#date})
@TableIndex(name: 'idx_transactions_category_id', columns: {#categoryId})
@TableIndex(name: 'idx_transactions_source_id', columns: {#sourceId})
@TableIndex(name: 'idx_transactions_deleted_at', columns: {#deletedAt})
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  IntColumn get amount => integer()(); // selalu positif dalam Rupiah
  TextColumn get kind => text()(); // income, expense, transfer, adjustment
  IntColumn get sourceId => integer().references(FundingSources, #id)();
  IntColumn get targetSourceId =>
      integer().nullable().references(FundingSources, #id)();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
  TextColumn get note => text().nullable()();
  TextColumn get receiptImagePath => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

class BalanceSnapshots extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sourceId => integer().references(FundingSources, #id)();
  DateTimeColumn get date => dateTime()();
  IntColumn get balance => integer()(); // bilangan bulat Rupiah
}

class Goals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get targetAmount => integer()(); // bilangan bulat Rupiah
  DateTimeColumn get deadline => dateTime()();
  IntColumn get priority => integer().withDefault(const Constant(1))();
  BoolColumn get isEmergencyFund =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class GoalAllocations extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get goalId =>
      integer().references(Goals, #id, onDelete: KeyAction.cascade)();
  IntColumn get amount => integer()(); // bilangan bulat Rupiah
  DateTimeColumn get date => dateTime()();
}

class BudgetPlans extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get month => dateTime()(); // awal bulan (YYYY-MM-01)
  IntColumn get incomeReference => integer().withDefault(const Constant(0))();
}

class BudgetAllocations extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get planId =>
      integer().references(BudgetPlans, #id, onDelete: KeyAction.cascade)();
  TextColumn get group => text()(); // kebutuhan, keinginan, tabungan
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
  IntColumn get goalId => integer().nullable().references(Goals, #id)();
  IntColumn get percent => integer().withDefault(const Constant(0))();
  IntColumn get amount => integer().withDefault(const Constant(0))();
}
