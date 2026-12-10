import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:catat_uang/core/theme/app_theme.dart';
import 'package:catat_uang/core/utils/category_icon_mapper.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';
import 'package:catat_uang/presentation/providers/funding_source_provider.dart';
import 'package:catat_uang/presentation/providers/goal_budget_provider.dart';
import 'package:catat_uang/presentation/providers/history_provider.dart';
import 'package:catat_uang/presentation/providers/home_widget_provider.dart';
import 'package:catat_uang/presentation/providers/reconciliation_and_report_provider.dart';
import 'package:catat_uang/presentation/providers/streak_and_reminder_provider.dart';
import 'package:catat_uang/presentation/widgets/input_transaction_sheet.dart';

class HomeSummaryScreen extends ConsumerWidget {
  final VoidCallback? onSeeAllHistory;
  final VoidCallback? onOpenFunds;

  const HomeSummaryScreen({
    super.key,
    this.onSeeAllHistory,
    this.onOpenFunds,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletAsync = ref.watch(walletSummaryProvider);
    final reportAsync = ref.watch(monthlyReportProvider);
    final budgetAsync = ref.watch(goalBudgetOverviewProvider);
    final streakAsync = ref.watch(dailyStreakProvider);
    final historyState = ref.watch(historyProvider);
    final isMasked = ref.watch(homeWidgetMaskProvider).valueOrNull ?? false;
    final sources = ref.watch(allFundingSourcesProvider).valueOrNull ?? [];
    final categories = ref.watch(allCategoriesProvider).valueOrNull ?? [];
    final colorScheme = Theme.of(context).colorScheme;

    final sourceMap = <int, FundingSource>{
      for (final s in sources) s.id: s,
    };
    final categoryMap = <int, Category>{
      for (final c in categories) c.id: c,
    };

    final recentTransactions = historyState.rawItems.take(4).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 48),
      children: [
        // 1. Hero Card Total Uang Aktif (Glassmorphic Slate Teal)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.slateTeal.withValues(alpha: 0.95),
                AppColors.slateTealDark,
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.25),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.slateTeal.withValues(alpha: 0.32),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        'Total Uang Aktif',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref
                              .read(homeWidgetMaskProvider.notifier)
                              .setMaskBalance(!isMasked);
                        },
                        child: Icon(
                          isMasked
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 18,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                  if (onOpenFunds != null)
                    InkWell(
                      onTap: onOpenFunds,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              walletAsync.maybeWhen(
                                data: (w) => '${w.activeSources.length} Dana',
                                orElse: () => 'Kelola Dana',
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              walletAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: LinearProgressIndicator(color: Colors.white),
                ),
                error: (e, _) => Text(
                  'Gagal memuat saldo: $e',
                  style: const TextStyle(color: Colors.white),
                ),
                data: (wallet) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    isMasked
                        ? 'Rp ••••••'
                        : RupiahFormatter.format(wallet.totalMoney),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              streakAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (streak) => Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: Color(0xFFFBBF24),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Streak catat harian: ${streak.currentStreak} hari',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 2. Tombol Cepat "+ Transaksi Baru"
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            onPressed: () {
              HapticFeedback.mediumImpact();
              showInputTransactionSheet(context);
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.slateTeal,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
            label: const Text(
              'Transaksi Baru',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // 3. Kartu Arus Kas & Sisa Anggaran (Glassmorphism Card)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surface.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: colorScheme.outline.withValues(alpha: 0.22),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: colorScheme.shadow.withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              reportAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (e, _) => Text('Gagal memuat arus kas: $e'),
                data: (report) {
                  final monthLabel =
                      DateFormat('MMMM yyyy').format(report.month);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Arus Kas $monthLabel',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: report.currentSummary.netCashflow >= 0
                                  ? colorScheme.tertiaryContainer
                                  : colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              report.currentSummary.netCashflow >= 0
                                  ? 'Surplus'
                                  : 'Defisit',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: report.currentSummary.netCashflow >= 0
                                    ? colorScheme.onTertiaryContainer
                                    : colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _CashflowPill(
                              label: 'Pemasukan',
                              amount: RupiahFormatter.format(
                                report.currentSummary.totalIncome,
                              ),
                              icon: Icons.arrow_downward_rounded,
                              color: colorScheme.tertiary,
                              bgColor: colorScheme.tertiaryContainer
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CashflowPill(
                              label: 'Pengeluaran',
                              amount: RupiahFormatter.format(
                                report.currentSummary.totalExpense,
                              ),
                              icon: Icons.arrow_upward_rounded,
                              color: colorScheme.error,
                              bgColor: colorScheme.errorContainer
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              budgetAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (overview) {
                  if (overview.totalBudgetAllocated <= 0) {
                    return const SizedBox.shrink();
                  }
                  final usedRatio = (overview.totalBudgetSpent /
                          overview.totalBudgetAllocated)
                      .clamp(0.0, 1.0);
                  final now = DateTime.now();
                  final daysInMonth =
                      DateUtils.getDaysInMonth(now.year, now.month);
                  final remainingDays =
                      (daysInMonth - now.day + 1).clamp(1, 31);
                  final dailySafeAllowance = overview.totalBudgetRemaining > 0
                      ? overview.totalBudgetRemaining ~/ remainingDays
                      : 0;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Sisa Anggaran Bulan Ini',
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            RupiahFormatter.format(
                              overview.totalBudgetRemaining,
                            ),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: overview.totalBudgetRemaining < 0
                                  ? colorScheme.error
                                  : colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: usedRatio,
                          minHeight: 8,
                          backgroundColor:
                              colorScheme.surfaceContainerHighest,
                          color: overview.totalBudgetRemaining < 0
                              ? colorScheme.error
                              : colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        overview.totalBudgetRemaining > 0
                            ? 'Batas aman harian: ${RupiahFormatter.format(dailySafeAllowance)}/hari ($remainingDays hari tersisa)'
                            : 'Anggaran bulanan telah melampaui batas alokasi.',
                        style:
                            Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // 4. Ringkasan 4 Transaksi Terbaru (Glassmorphism Card)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Transaksi Terbaru',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            if (onSeeAllHistory != null)
              TextButton(
                onPressed: onSeeAllHistory,
                child: const Text('Lihat Semua'),
              ),
          ],
        ),
        const SizedBox(height: 4),

        if (historyState.isInitialLoading)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colorScheme.surface.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: colorScheme.outline.withValues(alpha: 0.22),
              ),
            ),
            child: const Center(child: CircularProgressIndicator()),
          )
        else if (recentTransactions.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colorScheme.surface.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: colorScheme.outline.withValues(alpha: 0.22),
              ),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 36,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(
                  'Belum ada transaksi tercatat.\nKetuk "Transaksi Baru" untuk mulai mencatat.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surface.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: colorScheme.outline.withValues(alpha: 0.22),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.shadow.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: List.generate(recentTransactions.length, (index) {
                final txRow = recentTransactions[index];
                final kind = TransactionKind.fromString(txRow.kind);
                final category = txRow.categoryId != null
                    ? categoryMap[txRow.categoryId]
                    : null;
                final source = sourceMap[txRow.sourceId];
                final targetSource = txRow.targetSourceId != null
                    ? sourceMap[txRow.targetSourceId]
                    : null;

                final isGoalAllocation = txRow.note != null &&
                    txRow.note!.startsWith('[Tabungan]');
                final title = switch (kind) {
                  TransactionKind.transfer =>
                    'Transfer ke ${targetSource?.name ?? "?"}',
                  TransactionKind.adjustment =>
                    category?.name ?? 'Penyesuaian Saldo',
                  _ => isGoalAllocation
                      ? 'Alokasi Tabungan'
                      : (category?.name ?? 'Tanpa Kategori'),
                };

                final dateLabel = DateFormat('dd MMM').format(txRow.date);
                final subtitle =
                    '${source?.name ?? "Dana"} • $dateLabel${(txRow.note != null && txRow.note!.trim().isNotEmpty) ? " • ${txRow.note!.trim()}" : ""}';

                final txEntity = TransactionEntity(
                  id: txRow.id,
                  date: txRow.date,
                  amount: txRow.amount,
                  kind: kind,
                  sourceId: txRow.sourceId,
                  targetSourceId: txRow.targetSourceId,
                  categoryId: txRow.categoryId,
                  note: txRow.note,
                  createdAt: txRow.createdAt,
                  deletedAt: txRow.deletedAt,
                );

                final prefix = switch (kind) {
                  TransactionKind.income => '+',
                  TransactionKind.expense => '-',
                  TransactionKind.transfer => '',
                  TransactionKind.adjustment =>
                    txEntity.signedAdjustmentAmount >= 0 ? '+' : '-',
                };

                final amountColor = switch (kind) {
                  TransactionKind.income => colorScheme.tertiary,
                  TransactionKind.expense => colorScheme.error,
                  TransactionKind.transfer => colorScheme.primary,
                  TransactionKind.adjustment =>
                    txEntity.signedAdjustmentAmount >= 0
                        ? colorScheme.tertiary
                        : colorScheme.error,
                };

                return Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 2,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: colorScheme.secondaryContainer,
                        child: Icon(
                          kind == TransactionKind.transfer
                              ? Icons.swap_horiz_rounded
                              : CategoryIconMapper.fromName(
                                  category?.icon ?? '',
                                ),
                          size: 20,
                          color: colorScheme.onSecondaryContainer,
                        ),
                      ),
                      title: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: Text(
                        '$prefix${RupiahFormatter.format(txRow.amount)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: amountColor,
                        ),
                      ),
                    ),
                    if (index < recentTransactions.length - 1)
                      const Divider(height: 1, indent: 68),
                  ],
                );
              }),
            ),
          ),
      ],
    );
  }
}

class _CashflowPill extends StatelessWidget {
  final String label;
  final String amount;
  final IconData icon;
  final Color color;
  final Color bgColor;

  const _CashflowPill({
    required this.label,
    required this.amount,
    required this.icon,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
