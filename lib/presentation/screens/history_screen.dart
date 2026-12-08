import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:catat_uang/core/utils/category_icon_mapper.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/entities/daily_transaction_group.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';
import 'package:catat_uang/presentation/providers/history_provider.dart';
import 'package:catat_uang/presentation/widgets/edit_transaction_sheet.dart';
import 'package:catat_uang/presentation/widgets/top_toast_notification.dart';

sealed class _HistoryListRow {
  const _HistoryListRow();
}

class _DayHeaderRow extends _HistoryListRow {
  final DailyTransactionGroup group;
  const _DayHeaderRow(this.group);
}

class _TransactionItemRow extends _HistoryListRow {
  final TransactionEntity entity;
  final Transaction rawRow;
  const _TransactionItemRow(this.entity, this.rawRow);
}

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final threshold = _scrollController.position.maxScrollExtent - 320;
    if (_scrollController.position.pixels >= threshold) {
      ref.read(historyProvider.notifier).loadMore();
    }
  }

  String _formatDayTitle(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final target = DateTime(date.year, date.month, date.day);

    if (target == today) {
      return 'Hari Ini • ${DateFormat('dd MMM yyyy').format(target)}';
    }
    if (target == yesterday) {
      return 'Kemarin • ${DateFormat('dd MMM yyyy').format(target)}';
    }
    return DateFormat('EEEE, dd MMM yyyy').format(target);
  }

  Future<void> _showMonthFilterPicker(DateTime? currentMonth) async {
    final now = DateTime.now();
    final months = List<DateTime>.generate(
      24,
          (i) => DateTime(now.year, now.month - i, 1),
    );

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text(
                  'Semua Bulan',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing: currentMonth == null ? const Icon(Icons.check) : null,
                onTap: () {
                  ref.read(historyProvider.notifier).setMonthFilter(null);
                  Navigator.pop(sheetCtx);
                },
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: months.length,
                  itemBuilder: (_, index) {
                    final m = months[index];
                    final isSelected = currentMonth != null &&
                        currentMonth.year == m.year &&
                        currentMonth.month == m.month;
                    return ListTile(
                      title: Text(DateFormat('MMMM yyyy').format(m)),
                      trailing: isSelected ? const Icon(Icons.check) : null,
                      onTap: () {
                        ref.read(historyProvider.notifier).setMonthFilter(m);
                        Navigator.pop(sheetCtx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showCategoryFilterPicker(
      List<Category> categories,
      int? currentCategoryId,
      ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text(
                  'Semua Kategori',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing:
                currentCategoryId == null ? const Icon(Icons.check) : null,
                onTap: () {
                  ref.read(historyProvider.notifier).setCategoryFilter(null);
                  Navigator.pop(sheetCtx);
                },
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: categories.length,
                  itemBuilder: (_, index) {
                    final cat = categories[index];
                    final isSelected = cat.id == currentCategoryId;
                    return ListTile(
                      leading: Icon(CategoryIconMapper.fromName(cat.icon)),
                      title: Text(cat.name),
                      subtitle: Text(
                        cat.kind == 'income' ? 'Pemasukan' : 'Pengeluaran',
                      ),
                      trailing: isSelected ? const Icon(Icons.check) : null,
                      onTap: () {
                        ref
                            .read(historyProvider.notifier)
                            .setCategoryFilter(cat.id);
                        Navigator.pop(sheetCtx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showSourceFilterPicker(
      List<FundingSource> sources,
      int? currentSourceId,
      ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text(
                  'Semua Sumber Dana',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                trailing:
                currentSourceId == null ? const Icon(Icons.check) : null,
                onTap: () {
                  ref.read(historyProvider.notifier).setSourceFilter(null);
                  Navigator.pop(sheetCtx);
                },
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: sources.length,
                  itemBuilder: (_, index) {
                    final src = sources[index];
                    final isSelected = src.id == currentSourceId;
                    return ListTile(
                      title: Text(src.name),
                      subtitle: Text(src.type.toUpperCase()),
                      trailing: isSelected ? const Icon(Icons.check) : null,
                      onTap: () {
                        ref
                            .read(historyProvider.notifier)
                            .setSourceFilter(src.id);
                        Navigator.pop(sheetCtx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openEditSheet(Transaction rawTx) async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => EditTransactionSheet(transaction: rawTx),
    );
    if (updated == true && mounted) {
      TopToast.showSuccess(context, 'Transaksi diperbarui');
    }
  }

  Future<void> _handleSoftDelete(Transaction rawTx) async {
    final notifier = ref.read(historyProvider.notifier);
    await notifier.softDeleteTransaction(rawTx.id);
    if (!mounted) return;

    TopToast.showDelete(
      context,
      'Transaksi dihapus',
      actionLabel: 'Urungkan',
      onAction: () {
        notifier.restoreTransaction(rawTx.id);
        if (mounted) {
          TopToast.showInfo(context, 'Transaksi dipulihkan');
        }
      },
    );
  }

  Future<void> _handleSeed5000() async {
    final sw = Stopwatch()..start();
    final inserted =
    await ref.read(historyProvider.notifier).seed5000DummyTransactions();
    sw.stop();
    if (!mounted) return;
    TopToast.showInfo(
      context,
      '$inserted transaksi uji dibuat & dimuat dalam ${sw.elapsedMilliseconds} ms',
    );
  }

  Future<void> _handleClearDummy() async {
    final deleted =
    await ref.read(historyProvider.notifier).clearDummyTransactions();
    if (!mounted) return;
    TopToast.showDelete(context, '$deleted transaksi uji dihapus');
  }

  @override
  Widget build(BuildContext context) {
    final historyState = ref.watch(historyProvider);
    final notifier = ref.read(historyProvider.notifier);
    final totalCountAsync = ref.watch(activeTransactionCountProvider);
    final sources = ref.watch(allFundingSourcesProvider).valueOrNull ?? [];
    final categories = ref.watch(allCategoriesProvider).valueOrNull ?? [];

    final sourceMap = <int, FundingSource>{
      for (final s in sources) s.id: s,
    };
    final categoryMap = <int, Category>{
      for (final c in categories) c.id: c,
    };
    final rawRowMap = <int, Transaction>{
      for (final r in historyState.rawItems) r.id: r,
    };

    // Meratakan grup harian & transaksi menjadi daftar tunggal untuk ListView.builder
    final flatRows = <_HistoryListRow>[];
    for (final group in historyState.dailyGroups) {
      flatRows.add(_DayHeaderRow(group));
      for (final entity in group.transactions) {
        final rawRow = rawRowMap[entity.id];
        if (rawRow != null) {
          flatRows.add(_TransactionItemRow(entity, rawRow));
        }
      }
    }

    final colorScheme = Theme.of(context).colorScheme;
    final filter = historyState.filter;
    final selectedCatName = filter.categoryId != null
        ? categoryMap[filter.categoryId]?.name ?? 'Kategori'
        : 'Kategori';
    final selectedSourceName = filter.sourceId != null
        ? sourceMap[filter.sourceId]?.name ?? 'Sumber Dana'
        : 'Sumber Dana';
    final selectedMonthLabel = filter.month != null
        ? DateFormat('MMM yyyy').format(filter.month!)
        : 'Bulan';

    return Column(
      children: [
        // 1. Bilah Pencarian Catatan & Menu Uji Performa
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari catatan transaksi...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: filter.searchQuery.isNotEmpty
                        ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        notifier.setSearchQuery('');
                      },
                    )
                        : null,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: notifier.setSearchQuery,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Opsi Uji Performa',
                onSelected: (value) {
                  if (value == 'seed_5000') {
                    _handleSeed5000();
                  } else if (value == 'clear_dummy') {
                    _handleClearDummy();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'seed_5000',
                    child: Text('Isi 5.000 Transaksi Uji'),
                  ),
                  PopupMenuItem(
                    value: 'clear_dummy',
                    child: Text('Hapus Transaksi Uji'),
                  ),
                ],
              ),
            ],
          ),
        ),

        // 2. Baris Filter: Bulan, Kategori, Sumber Dana
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              FilterChip(
                avatar: const Icon(Icons.calendar_month, size: 16),
                label: Text(selectedMonthLabel),
                selected: filter.month != null,
                onSelected: (_) => _showMonthFilterPicker(filter.month),
              ),
              const SizedBox(width: 8),
              FilterChip(
                avatar: const Icon(Icons.category_outlined, size: 16),
                label: Text(selectedCatName),
                selected: filter.categoryId != null,
                onSelected: (_) =>
                    _showCategoryFilterPicker(categories, filter.categoryId),
              ),
              const SizedBox(width: 8),
              FilterChip(
                avatar:
                const Icon(Icons.account_balance_wallet_outlined, size: 16),
                label: Text(selectedSourceName),
                selected: filter.sourceId != null,
                onSelected: (_) =>
                    _showSourceFilterPicker(sources, filter.sourceId),
              ),
              if (filter.hasActiveFilter) ...[
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.refresh, size: 16),
                  label: const Text('Reset'),
                  onPressed: () {
                    _searchController.clear();
                    notifier.resetFilters();
                  },
                ),
              ],
            ],
          ),
        ),

        // Info jumlah transaksi aktif
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Dimuat: ${historyState.rawItems.length} transaksi',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              totalCountAsync.when(
                data: (count) => Text(
                  'Total aktif: $count',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ],
          ),
        ),

        // 3. Daftar Transaksi Dikelompokkan Per Hari (Lazy Loading / Paging)
        Expanded(
          child: historyState.isInitialLoading
              ? const Center(child: CircularProgressIndicator())
              : flatRows.isEmpty
              ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                filter.hasActiveFilter
                    ? 'Tidak ada transaksi yang cocok dengan filter.'
                    : 'Belum ada transaksi tercatat.\nMulai catat lewat tombol + Catat atau menu uji 5.000 data.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ),
          )
              : ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.only(bottom: 24),
            itemCount:
            flatRows.length + (historyState.isLoadingMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= flatRows.length) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final item = flatRows[index];
              if (item is _DayHeaderRow) {
                final group = item.group;
                return Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  color: colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.55),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _formatDayTitle(group.date),
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (group.totalIncome > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            '+${RupiahFormatter.format(group.totalIncome)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                      if (group.totalExpense > 0)
                        Text(
                          '-${RupiahFormatter.format(group.totalExpense)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                );
              }

              final txRow = (item as _TransactionItemRow).rawRow;
              final txEntity = item.entity;
              final category = txRow.categoryId != null
                  ? categoryMap[txRow.categoryId]
                  : null;
              final source = sourceMap[txRow.sourceId];
              final targetSource = txRow.targetSourceId != null
                  ? sourceMap[txRow.targetSourceId]
                  : null;

              final isGoalAllocation = txRow.note != null &&
                  txRow.note!.startsWith('[Tabungan]');
              final titleText = switch (txEntity.kind) {
                TransactionKind.transfer =>
                'Transfer: ${source?.name ?? "?"} → ${targetSource?.name ?? "?"}',
                TransactionKind.adjustment =>
                category?.name ?? 'Penyesuaian Saldo',
                _ => isGoalAllocation
                    ? 'Alokasi Tabungan'
                    : (category?.name ?? 'Tanpa Kategori'),
              };

              final subtitleParts = <String>[
                if (txEntity.kind != TransactionKind.transfer &&
                    source != null)
                  source.name,
                if (txRow.note != null &&
                    txRow.note!.trim().isNotEmpty)
                  txRow.note!.trim(),
              ];

              final amountPrefix = switch (txEntity.kind) {
                TransactionKind.income => '+',
                TransactionKind.expense => '-',
                TransactionKind.transfer => '',
                TransactionKind.adjustment =>
                txEntity.signedAdjustmentAmount >= 0 ? '+' : '-',
              };

              final amountColor = switch (txEntity.kind) {
                TransactionKind.income => colorScheme.primary,
                TransactionKind.expense => colorScheme.error,
                TransactionKind.transfer => colorScheme.tertiary,
                TransactionKind.adjustment =>
                txEntity.signedAdjustmentAmount >= 0
                    ? colorScheme.primary
                    : colorScheme.error,
              };

              return Dismissible(
                key: ValueKey('tx_${txRow.id}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: colorScheme.error,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Icon(
                    Icons.delete_outline,
                    color: colorScheme.onError,
                  ),
                ),
                onDismissed: (_) => _handleSoftDelete(txRow),
                child: ListTile(
                  onTap: () => _openEditSheet(txRow),
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.secondaryContainer,
                    child: Icon(
                      txEntity.kind == TransactionKind.transfer
                          ? Icons.swap_horiz
                          : CategoryIconMapper.fromName(
                        category?.icon ?? '',
                      ),
                      size: 20,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                  title: Text(
                    titleText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: subtitleParts.isNotEmpty
                      ? Text(
                    subtitleParts.join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                      : null,
                  trailing: Text(
                    '$amountPrefix${RupiahFormatter.format(txRow.amount)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: amountColor,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}