import 'package:drift/drift.dart';
import 'package:catat_uang/data/database/daos/budget_dao.dart';
import 'package:catat_uang/data/database/daos/category_dao.dart';
import 'package:catat_uang/data/database/daos/funding_source_dao.dart';
import 'package:catat_uang/data/database/daos/goal_dao.dart';
import 'package:catat_uang/data/database/daos/snapshot_dao.dart';
import 'package:catat_uang/data/database/daos/transaction_dao.dart';
import 'package:catat_uang/data/database/encrypted_database_opener.dart';
import 'package:catat_uang/data/database/tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    FundingSources,
    Categories,
    Transactions,
    BalanceSnapshots,
    Goals,
    GoalAllocations,
    BudgetPlans,
    BudgetAllocations,
  ],
  daos: [
    FundingSourceDao,
    CategoryDao,
    TransactionDao,
    SnapshotDao,
    GoalDao,
    BudgetDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? EncryptedDatabaseOpener.open());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await _seedDefaultCategories();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          await m.createTable(goals);
          await m.createTable(goalAllocations);
          await m.createTable(budgetPlans);
          await m.createTable(budgetAllocations);
        }
        if (from < 3) {
          await m.addColumn(categories, categories.budgetLimit);
        }
        if (from < 4) {
          await m.addColumn(transactions, transactions.receiptImagePath);
        }
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _seedDefaultCategories() async {
    final defaultCategories = <CategoriesCompanion>[
      // 9 Kategori Pengeluaran (expense)
      CategoriesCompanion.insert(
        name: 'Makan & Minum',
        kind: 'expense',
        icon: 'restaurant',
      ),
      CategoriesCompanion.insert(
        name: 'Transportasi',
        kind: 'expense',
        icon: 'directions_car',
      ),
      CategoriesCompanion.insert(
        name: 'Belanja Harian',
        kind: 'expense',
        icon: 'shopping_bag',
      ),
      CategoriesCompanion.insert(
        name: 'Tagihan & Utilitas',
        kind: 'expense',
        icon: 'receipt_long',
      ),
      CategoriesCompanion.insert(
        name: 'Hiburan',
        kind: 'expense',
        icon: 'movie',
      ),
      CategoriesCompanion.insert(
        name: 'Kesehatan',
        kind: 'expense',
        icon: 'medical_services',
      ),
      CategoriesCompanion.insert(
        name: 'Pendidikan',
        kind: 'expense',
        icon: 'school',
      ),
      CategoriesCompanion.insert(
        name: 'Biaya Admin',
        kind: 'expense',
        icon: 'payments',
      ),
      CategoriesCompanion.insert(
        name: 'Tidak tercatat',
        kind: 'expense',
        icon: 'help_outline',
      ),
      // 3 Kategori Pemasukan (income)
      CategoriesCompanion.insert(
        name: 'Gaji',
        kind: 'income',
        icon: 'work',
      ),
      CategoriesCompanion.insert(
        name: 'Bonus & Hadiah',
        kind: 'income',
        icon: 'card_giftcard',
      ),
      CategoriesCompanion.insert(
        name: 'Pemasukan Lainnya',
        kind: 'income',
        icon: 'attach_money',
      ),
    ];

    await batch((batch) {
      batch.insertAll(categories, defaultCategories);
    });
  }
}
