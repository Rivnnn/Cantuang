import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/database/app_database.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final allFundingSourcesProvider = StreamProvider<List<FundingSource>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.fundingSourceDao.watchAllSources();
});

final activeFundingSourcesProvider = StreamProvider<List<FundingSource>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.fundingSourceDao.watchActiveSources();
});

final allCategoriesProvider = StreamProvider<List<Category>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.categoryDao.watchAllCategories();
});

final expenseCategoriesProvider = StreamProvider<List<Category>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.categoryDao.watchActiveCategoriesByKind('expense');
});

final incomeCategoriesProvider = StreamProvider<List<Category>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.categoryDao.watchActiveCategoriesByKind('income');
});

final lastUsedSourceIdProvider = FutureProvider<int?>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.transactionDao.getLastUsedSourceId();
});

final activeTransactionCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.transactionDao.watchActiveTransactionCount();
});