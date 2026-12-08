import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
// import 'package:catat_uang/domain/entities/spending_habit_analysis.dart';
import 'package:catat_uang/presentation/providers/reconciliation_and_report_provider.dart';
import 'package:catat_uang/presentation/providers/report_pdf_provider.dart';
import 'package:catat_uang/presentation/providers/spending_habit_provider.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  static const List<Color> _palette = <Color>[
    Color(0xFF1B6EF3),
    Color(0xFFE65100),
    Color(0xFF2E7D32),
    Color(0xFF8E24AA),
    Color(0xFFD81B60),
    Color(0xFF00838F),
    Color(0xFFF9A825),
    Color(0xFF5D4037),
    Color(0xFF546E7A),
  ];

  void _shiftMonth(WidgetRef ref, DateTime current, int deltaMonths) {
    ref.read(selectedReportMonthProvider.notifier).state =
        DateTime(current.year, current.month + deltaMonths, 1);
  }

  Future<void> _handleExportPdf(
      BuildContext context,
      WidgetRef ref,
      MonthlyReportData report,
      ) async {
    final result =
    await ref.read(reportPdfExportProvider.notifier).exportReport(report);
    if (!context.mounted) return;

    if (result == null) {
      final err = ref.read(reportPdfExportProvider).errorMessage ??
          'Gagal mengekspor laporan PDF.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      );
      return;
    }

    final sizeKb = (result.byteLength / 1024).ceil();
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Laporan PDF Berhasil Diunduh'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Periode: ${DateFormat('MMMM yyyy').format(report.month)} ($sizeKb KB)',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'File "${result.fileName}" telah disimpan ke folder Download perangkat Anda.',
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: result.filePath));
              Navigator.pop(dialogCtx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Lokasi file disalin')),
              );
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Salin Lokasi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Selesai'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedMonth = ref.watch(selectedReportMonthProvider);
    final reportAsync = ref.watch(monthlyReportProvider);
    final pdfState = ref.watch(reportPdfExportProvider);
    final habitAsync = ref.watch(spendingHabitAnalysisProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final monthLabel = DateFormat('MMMM yyyy').format(selectedMonth);

    return Column(
      children: [
          // Pemilih Bulan + Tombol Ekspor PDF
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Bulan Sebelumnya',
                      icon: const Icon(Icons.chevron_left),
                      onPressed: () => _shiftMonth(ref, selectedMonth, -1),
                    ),
                    Expanded(
                      child: Text(
                        monthLabel,
                        textAlign: TextAlign.center,
                        style:
                        Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Bulan Berikutnya',
                      icon: const Icon(Icons.chevron_right),
                      onPressed: () => _shiftMonth(ref, selectedMonth, 1),
                    ),
                    IconButton(
                      tooltip: 'Ekspor PDF',
                      icon: pdfState.isExporting
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child:
                        CircularProgressIndicator(strokeWidth: 2),
                      )
                          : const Icon(Icons.picture_as_pdf_outlined),
                      onPressed:
                      (pdfState.isExporting || !reportAsync.hasValue)
                          ? null
                          : () => _handleExportPdf(
                        context,
                        ref,
                        reportAsync.value!,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Expanded(
            child: reportAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) =>
                  Center(child: Text('Gagal memuat laporan bulanan: $err')),
              data: (report) {
                final income = report.currentSummary.totalIncome;
                final expense = report.currentSummary.totalExpense;
                final net = report.currentSummary.netCashflow;
                final diffPrev = report.expenseDiffFromPrevious;
                final pctPrev = report.expenseChangePercentFromPrevious;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    // 1. Ringkasan Pemasukan, Pengeluaran, & Selisih
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryMetricCard(
                            label: 'Pemasukan',
                            value: RupiahFormatter.format(income),
                            valueColor: colorScheme.primary,
                            icon: Icons.arrow_downward,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SummaryMetricCard(
                            label: 'Pengeluaran',
                            value: RupiahFormatter.format(expense),
                            valueColor: colorScheme.error,
                            icon: Icons.arrow_upward,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Arus Kas Bersih',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  '${net >= 0 ? '+' : '-'}${RupiahFormatter.format(net.abs())}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: net >= 0
                                        ? colorScheme.primary
                                        : colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 18),
                            Row(
                              children: [
                                Icon(
                                  diffPrev <= 0
                                      ? Icons.trending_down
                                      : Icons.trending_up,
                                  size: 18,
                                  color: diffPrev <= 0
                                      ? colorScheme.primary
                                      : colorScheme.error,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    pctPrev == null
                                        ? 'Belum ada data pengeluaran bulan lalu sebagai pembanding.'
                                        : diffPrev == 0
                                        ? 'Pengeluaran sama persis dengan bulan lalu.'
                                        : diffPrev < 0
                                        ? 'Pengeluaran turun ${RupiahFormatter.format(diffPrev.abs())} (${pctPrev.abs()}%) dibanding bulan lalu.'
                                        : 'Pengeluaran naik ${RupiahFormatter.format(diffPrev)} (+$pctPrev%) dibanding bulan lalu.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 2. Grafik Pengeluaran per Kategori (PieChart fl_chart)
                    Text(
                      'Pengeluaran per Kategori',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),

                    if (report.expenseByCategory.isEmpty || expense == 0)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Belum ada pengeluaran tercatat pada bulan ini.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              SizedBox(
                                height: 210,
                                child: PieChart(
                                  PieChartData(
                                    centerSpaceRadius: 42,
                                    sectionsSpace: 2,
                                    sections:
                                    List<PieChartSectionData>.generate(
                                      report.expenseByCategory.length,
                                          (i) {
                                        final item =
                                        report.expenseByCategory[i];
                                        final pct = report.categorySharePercent(
                                          item.totalAmount,
                                        );
                                        final color =
                                        _palette[i % _palette.length];
                                        return PieChartSectionData(
                                          value: item.totalAmount.toDouble(),
                                          color: color,
                                          radius: 52,
                                          title: pct >= 7 ? '$pct%' : '',
                                          titleStyle: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              const Divider(height: 24),
                              ...List<Widget>.generate(
                                report.expenseByCategory.length,
                                    (i) {
                                  final item = report.expenseByCategory[i];
                                  final pct = report
                                      .categorySharePercent(item.totalAmount);
                                  final color = _palette[i % _palette.length];

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            color: color,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.categoryName,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              Text(
                                                '${item.transactionCount} transaksi • $pct%',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          RupiahFormatter.format(
                                            item.totalAmount,
                                          ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),

                    const SizedBox(height: 16),

                    // 3. Tren 6 Bulan Terakhir (BarChart fl_chart)
                    Text(
                      'Tren Pemasukan vs Pengeluaran (6 Bulan)',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
                        child: Column(
                          children: [
                            SizedBox(
                              height: 200,
                              child: BarChart(
                                BarChartData(
                                  borderData: FlBorderData(show: false),
                                  gridData: const FlGridData(
                                    show: true,
                                    drawVerticalLine: false,
                                  ),
                                  titlesData: FlTitlesData(
                                    topTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                    rightTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                    leftTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        reservedSize: 28,
                                        getTitlesWidget: (value, meta) {
                                          final idx = value.toInt();
                                          if (idx < 0 ||
                                              idx >=
                                                  report.sixMonthTrend.length) {
                                            return const SizedBox.shrink();
                                          }
                                          final m =
                                              report.sixMonthTrend[idx].month;
                                          return Padding(
                                            padding:
                                            const EdgeInsets.only(top: 6),
                                            child: Text(
                                              DateFormat('MMM').format(m),
                                              style:
                                              const TextStyle(fontSize: 11),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  barGroups: List<BarChartGroupData>.generate(
                                    report.sixMonthTrend.length,
                                        (i) {
                                      final row = report.sixMonthTrend[i];
                                      return BarChartGroupData(
                                        x: i,
                                        barsSpace: 4,
                                        barRods: [
                                          BarChartRodData(
                                            toY: row.income.toDouble(),
                                            color: colorScheme.primary,
                                            width: 10,
                                            borderRadius:
                                            BorderRadius.circular(3),
                                          ),
                                          BarChartRodData(
                                            toY: row.expense.toDouble(),
                                            color: colorScheme.error,
                                            width: 10,
                                            borderRadius:
                                            BorderRadius.circular(3),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _LegendDot(
                                  color: colorScheme.primary,
                                  label: 'Pemasukan',
                                ),
                                const SizedBox(width: 16),
                                _LegendDot(
                                  color: colorScheme.error,
                                  label: 'Pengeluaran',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 4. Kebiasaan Pengeluaran Harian & Mingguan
                    Text(
                      'Kebiasaan Pengeluaran Harian & Mingguan',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    habitAsync.when(
                      loading: () => const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      ),
                      error: (err, _) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('Gagal menganalisis kebiasaan: $err'),
                        ),
                      ),
                      data: (habit) {
                        if (habit.totalExpense == 0) {
                          return const Card(
                            child: Padding(
                              padding: EdgeInsets.all(20),
                              child: Text(
                                'Belum ada data pengeluaran untuk dianalisis pada bulan ini.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          );
                        }

                        return Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _SummaryMetricCard(
                                    label:
                                    'Rata-rata / Hari (${habit.elapsedOrTotalDays}h)',
                                    value: RupiahFormatter.format(
                                      habit.averageDailyExpense,
                                    ),
                                    valueColor: colorScheme.primary,
                                    icon: Icons.today_outlined,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _SummaryMetricCard(
                                    label: 'Hari Paling Boros',
                                    value:
                                    habit.peakSpendingDay?.fullName ?? '-',
                                    valueColor: colorScheme.error,
                                    icon: Icons.local_fire_department_outlined,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Rincian Pengeluaran per Pekan',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    ...habit.weeklyBuckets.map((bucket) {
                                      final pct = habit.weeklySharePercent(
                                        bucket.totalExpense,
                                      );
                                      return Padding(
                                        padding:
                                        const EdgeInsets.only(bottom: 10),
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                              MainAxisAlignment
                                                  .spaceBetween,
                                              children: [
                                                Text(
                                                  '${bucket.label} (Tgl ${bucket.dateRangeLabel})',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                                Text(
                                                  '${RupiahFormatter.format(bucket.totalExpense)} ($pct%)',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            LinearProgressIndicator(
                                              value:
                                              (pct / 100).clamp(0.0, 1.0),
                                              borderRadius:
                                              BorderRadius.circular(4),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                    const Divider(height: 16),
                                    Text(
                                      'Aktif mencatat pengeluaran pada ${habit.activeSpendingDays} dari ${habit.elapsedOrTotalDays} hari (${habit.totalTransactions} transaksi).',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final IconData icon;

  const _SummaryMetricCard({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: valueColor),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: valueColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}