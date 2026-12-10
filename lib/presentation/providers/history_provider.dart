import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/entities/daily_transaction_group.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/domain/services/history_grouper.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';

class HistoryFilter {
  final DateTime? month;
  final int? categoryId;
  final int? sourceId;
  final String searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;
  final int? minAmount;
  final int? maxAmount;

  const HistoryFilter({
    this.month,
    this.categoryId,
    this.sourceId,
    this.searchQuery = '',
    this.startDate,
    this.endDate,
    this.minAmount,
    this.maxAmount,
  });

  bool get hasActiveFilter =>
      month != null ||
      categoryId != null ||
      sourceId != null ||
      searchQuery.trim().isNotEmpty ||
      startDate != null ||
      endDate != null ||
      minAmount != null ||
      maxAmount != null;

  HistoryFilter copyWith({
    DateTime? month,
    bool clearMonth = false,
    int? categoryId,
    bool clearCategoryId = false,
    int? sourceId,
    bool clearSourceId = false,
    String? searchQuery,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    int? minAmount,
    bool clearMinAmount = false,
    int? maxAmount,
    bool clearMaxAmount = false,
  }) {
    return HistoryFilter(
      month: clearMonth ? null : (month ?? this.month),
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      sourceId: clearSourceId ? null : (sourceId ?? this.sourceId),
      searchQuery: searchQuery ?? this.searchQuery,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      minAmount: clearMinAmount ? null : (minAmount ?? this.minAmount),
      maxAmount: clearMaxAmount ? null : (maxAmount ?? this.maxAmount),
    );
  }
}

class HistoryState {
  final List<Transaction> rawItems;
  final List<DailyTransactionGroup> dailyGroups;
  final HistoryFilter filter;
  final bool isInitialLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;

  const HistoryState({
    this.rawItems = const [],
    this.dailyGroups = const [],
    this.filter = const HistoryFilter(),
    this.isInitialLoading = true,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.errorMessage,
  });

  HistoryState copyWith({
    List<Transaction>? rawItems,
    List<DailyTransactionGroup>? dailyGroups,
    HistoryFilter? filter,
    bool? isInitialLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return HistoryState(
      rawItems: rawItems ?? this.rawItems,
      dailyGroups: dailyGroups ?? this.dailyGroups,
      filter: filter ?? this.filter,
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class HistoryNotifier extends Notifier<HistoryState> {
  static const int pageSize = 50;
  final HistoryGrouper _grouper = const HistoryGrouper();
  Timer? _searchDebounce;

  @override
  HistoryState build() {
    ref.listen<AsyncValue<int>>(activeTransactionCountProvider, (prev, next) {
      if (prev?.valueOrNull != null &&
          next.valueOrNull != null &&
          prev?.valueOrNull != next.valueOrNull) {
        refreshKeepingLoadedWindow();
      }
    });

    ref.onDispose(() {
      _searchDebounce?.cancel();
    });

    Future.microtask(loadInitial);
    return const HistoryState(isInitialLoading: true);
  }

  TransactionEntity _toDomain(Transaction row) {
    return TransactionEntity(
      id: row.id,
      date: row.date,
      amount: row.amount,
      kind: TransactionKind.fromString(row.kind),
      sourceId: row.sourceId,
      targetSourceId: row.targetSourceId,
      categoryId: row.categoryId,
      note: row.note,
      createdAt: row.createdAt,
      deletedAt: row.deletedAt,
    );
  }

  List<DailyTransactionGroup> _buildGroups(List<Transaction> rows) {
    final entities = rows.map(_toDomain).toList(growable: false);
    return _grouper.groupByDay(entities);
  }

  Future<void> loadInitial() async {
    state = state.copyWith(isInitialLoading: true, clearErrorMessage: true);
    try {
      final db = ref.read(appDatabaseProvider);
      final rows = await db.transactionDao.fetchPagedTransactions(
        limit: pageSize,
        offset: 0,
        month: state.filter.month,
        categoryId: state.filter.categoryId,
        sourceId: state.filter.sourceId,
        searchQuery: state.filter.searchQuery,
        startDate: state.filter.startDate,
        endDate: state.filter.endDate,
        minAmount: state.filter.minAmount,
        maxAmount: state.filter.maxAmount,
      );

      state = state.copyWith(
        rawItems: rows,
        dailyGroups: _buildGroups(rows),
        isInitialLoading: false,
        hasMore: rows.length == pageSize,
      );
    } catch (e) {
      state = state.copyWith(
        isInitialLoading: false,
        errorMessage: 'Gagal memuat riwayat: $e',
      );
    }
  }

  Future<void> refreshKeepingLoadedWindow() async {
    try {
      final db = ref.read(appDatabaseProvider);
      final targetLimit = max(pageSize, state.rawItems.length);
      final rows = await db.transactionDao.fetchPagedTransactions(
        limit: targetLimit,
        offset: 0,
        month: state.filter.month,
        categoryId: state.filter.categoryId,
        sourceId: state.filter.sourceId,
        searchQuery: state.filter.searchQuery,
        startDate: state.filter.startDate,
        endDate: state.filter.endDate,
        minAmount: state.filter.minAmount,
        maxAmount: state.filter.maxAmount,
      );

      state = state.copyWith(
        rawItems: rows,
        dailyGroups: _buildGroups(rows),
        isInitialLoading: false,
        hasMore: rows.length == targetLimit,
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Gagal menyegarkan riwayat: $e');
    }
  }

  Future<void> loadMore() async {
    if (state.isInitialLoading || state.isLoadingMore || !state.hasMore) return;

    state = state.copyWith(isLoadingMore: true);
    try {
      final db = ref.read(appDatabaseProvider);
      final nextRows = await db.transactionDao.fetchPagedTransactions(
        limit: pageSize,
        offset: state.rawItems.length,
        month: state.filter.month,
        categoryId: state.filter.categoryId,
        sourceId: state.filter.sourceId,
        searchQuery: state.filter.searchQuery,
        startDate: state.filter.startDate,
        endDate: state.filter.endDate,
        minAmount: state.filter.minAmount,
        maxAmount: state.filter.maxAmount,
      );

      final combined = <Transaction>[...state.rawItems, ...nextRows];
      state = state.copyWith(
        rawItems: combined,
        dailyGroups: _buildGroups(combined),
        isLoadingMore: false,
        hasMore: nextRows.length == pageSize,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: 'Gagal memuat data berikutnya: $e',
      );
    }
  }

  void setMonthFilter(DateTime? month) {
    final normalized =
        month == null ? null : DateTime(month.year, month.month, 1);
    state = state.copyWith(
      filter: state.filter.copyWith(
        month: normalized,
        clearMonth: normalized == null,
      ),
    );
    loadInitial();
  }

  void setCategoryFilter(int? categoryId) {
    state = state.copyWith(
      filter: state.filter.copyWith(
        categoryId: categoryId,
        clearCategoryId: categoryId == null,
      ),
    );
    loadInitial();
  }

  void setSourceFilter(int? sourceId) {
    state = state.copyWith(
      filter: state.filter.copyWith(
        sourceId: sourceId,
        clearSourceId: sourceId == null,
      ),
    );
    loadInitial();
  }

  void setDateRangeFilter(DateTime? start, DateTime? end) {
    state = state.copyWith(
      filter: state.filter.copyWith(
        startDate: start,
        clearStartDate: start == null,
        endDate: end,
        clearEndDate: end == null,
      ),
    );
    loadInitial();
  }

  void setAmountRangeFilter(int? min, int? max) {
    state = state.copyWith(
      filter: state.filter.copyWith(
        minAmount: min,
        clearMinAmount: min == null,
        maxAmount: max,
        clearMaxAmount: max == null,
      ),
    );
    loadInitial();
  }

  void setSearchQuery(String query) {
    state = state.copyWith(
      filter: state.filter.copyWith(searchQuery: query),
    );
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      loadInitial();
    });
  }

  void resetFilters() {
    _searchDebounce?.cancel();
    state = state.copyWith(filter: const HistoryFilter());
    loadInitial();
  }

  Future<void> softDeleteTransaction(int id) async {
    final db = ref.read(appDatabaseProvider);
    final remaining =
        state.rawItems.where((item) => item.id != id).toList(growable: false);
    state = state.copyWith(
      rawItems: remaining,
      dailyGroups: _buildGroups(remaining),
    );

    await db.transactionDao.softDeleteTransaction(id);
  }

  Future<void> restoreTransaction(int id) async {
    final db = ref.read(appDatabaseProvider);
    await db.transactionDao.restoreTransaction(id);
    await refreshKeepingLoadedWindow();
  }

  Future<bool> updateTransaction(Transaction updatedRow) async {
    final db = ref.read(appDatabaseProvider);
    final ok = await db.transactionDao.updateTransaction(updatedRow);
    if (ok) {
      await refreshKeepingLoadedWindow();
    }
    return ok;
  }

  Future<int> seed5000DummyTransactions() async {
    state = state.copyWith(isInitialLoading: true);
    await loadInitial();
    return 0;
  }

  Future<int> clearDummyTransactions() async {
    state = state.copyWith(isInitialLoading: true);
    await loadInitial();
    return 0;
  }
}

final historyProvider =
    NotifierProvider<HistoryNotifier, HistoryState>(
  HistoryNotifier.new,
);
