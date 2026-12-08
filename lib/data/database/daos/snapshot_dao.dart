import 'package:drift/drift.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/database/tables.dart';

part 'snapshot_dao.g.dart';

@DriftAccessor(tables: [BalanceSnapshots])
class SnapshotDao extends DatabaseAccessor<AppDatabase>
    with _$SnapshotDaoMixin {
  SnapshotDao(super.db);

  Future<int> insertSnapshot(BalanceSnapshotsCompanion entry) {
    return into(balanceSnapshots).insert(entry);
  }

  Future<List<BalanceSnapshot>> getSnapshotsForSource(int sourceId) {
    return (select(balanceSnapshots)
      ..where((t) => t.sourceId.equals(sourceId))
      ..orderBy([
            (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]))
        .get();
  }

  Stream<List<BalanceSnapshot>> watchAllSnapshots() {
    return (select(balanceSnapshots)
      ..orderBy([
            (t) => OrderingTerm(expression: t.date, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
      ]))
        .watch();
  }
}