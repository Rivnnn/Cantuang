import 'package:drift/drift.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/data/database/tables.dart';

part 'funding_source_dao.g.dart';

@DriftAccessor(tables: [FundingSources])
class FundingSourceDao extends DatabaseAccessor<AppDatabase>
    with _$FundingSourceDaoMixin {
  FundingSourceDao(super.db);

  Future<List<FundingSource>> getAllSources() {
    return select(fundingSources).get();
  }

  Stream<List<FundingSource>> watchAllSources() {
    return select(fundingSources).watch();
  }

  Stream<List<FundingSource>> watchActiveSources() {
    return (select(fundingSources)..where((t) => t.isActive.equals(true)))
        .watch();
  }

  Future<int> insertSource(FundingSourcesCompanion entry) {
    return into(fundingSources).insert(entry);
  }

  Future<bool> updateSource(FundingSource source) {
    return update(fundingSources).replace(source);
  }

  Future<int> setSourceActive(int id, bool isActive) {
    return (update(fundingSources)..where((t) => t.id.equals(id))).write(
      FundingSourcesCompanion(isActive: Value(isActive)),
    );
  }
}