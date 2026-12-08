// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'snapshot_dao.dart';

// ignore_for_file: type=lint
mixin _$SnapshotDaoMixin on DatabaseAccessor<AppDatabase> {
  $BalanceSnapshotsTable get balanceSnapshots =>
      attachedDatabase.balanceSnapshots;
  SnapshotDaoManager get managers => SnapshotDaoManager(this);
}

class SnapshotDaoManager {
  final _$SnapshotDaoMixin _db;
  SnapshotDaoManager(this._db);
  $$BalanceSnapshotsTableTableManager get balanceSnapshots =>
      $$BalanceSnapshotsTableTableManager(
          _db.attachedDatabase, _db.balanceSnapshots);
}
