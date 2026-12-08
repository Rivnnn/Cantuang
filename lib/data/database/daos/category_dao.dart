import 'package:drift/drift.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/database/tables.dart';

part 'category_dao.g.dart';

@DriftAccessor(tables: [Categories])
class CategoryDao extends DatabaseAccessor<AppDatabase>
    with _$CategoryDaoMixin {
  CategoryDao(super.db);

  Future<List<Category>> getAllCategories() {
    return (select(categories)
      ..orderBy([
            (t) =>
            OrderingTerm(expression: t.usageCount, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.asc),
      ]))
        .get();
  }

  Stream<List<Category>> watchAllCategories() {
    return (select(categories)
      ..orderBy([
            (t) =>
            OrderingTerm(expression: t.usageCount, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.asc),
      ]))
        .watch();
  }

  Stream<List<Category>> watchActiveCategoriesByKind(String kind) {
    return (select(categories)
      ..where((t) => t.kind.equals(kind) & t.isArchived.equals(false))
      ..orderBy([
            (t) =>
            OrderingTerm(expression: t.usageCount, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.asc),
      ]))
        .watch();
  }

  Future<Category?> findByNameAndKind(String name, String kind) {
    return (select(categories)
      ..where((t) => t.name.equals(name) & t.kind.equals(kind)))
        .getSingleOrNull();
  }

  Future<int> insertCategory(CategoriesCompanion entry) {
    return into(categories).insert(entry);
  }

  Future<bool> updateCategory(Category category) {
    return update(categories).replace(category);
  }

  Future<int> setCategoryArchived(int id, bool isArchived) {
    return (update(categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(isArchived: Value(isArchived)),
    );
  }

  Future<void> incrementUsageCount(int id) async {
    await customStatement(
      'UPDATE categories SET usage_count = usage_count + 1 WHERE id = ?',
      [id],
    );
  }
}