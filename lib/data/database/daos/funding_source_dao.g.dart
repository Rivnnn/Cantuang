// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'funding_source_dao.dart';

// ignore_for_file: type=lint
mixin _$FundingSourceDaoMixin on DatabaseAccessor<AppDatabase> {
  $FundingSourcesTable get fundingSources => attachedDatabase.fundingSources;
  FundingSourceDaoManager get managers => FundingSourceDaoManager(this);
}

class FundingSourceDaoManager {
  final _$FundingSourceDaoMixin _db;
  FundingSourceDaoManager(this._db);
  $$FundingSourcesTableTableManager get fundingSources =>
      $$FundingSourcesTableTableManager(
          _db.attachedDatabase, _db.fundingSources);
}
