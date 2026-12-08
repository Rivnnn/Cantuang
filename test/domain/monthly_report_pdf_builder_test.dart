import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/data/database/daos/transaction_dao.dart';
import 'package:catat_uang/data/services/report_pdf_export_service.dart';
import 'package:catat_uang/domain/services/monthly_report_pdf_builder.dart';
import 'package:catat_uang/presentation/providers/reconciliation_and_report_provider.dart';

void main() {
  const builder = MonthlyReportPdfBuilder();

  group('MonthlyReportPdfBuilder & ReportPdfExportService', () {
    test('Menghasilkan biner PDF valid (%PDF-) untuk laporan bulanan lengkap',
            () async {
          final report = MonthlyReportData(
            month: DateTime(2026, 11, 1),
            currentSummary: const MonthlyCashflowSummary(
              totalIncome: 7500000,
              totalExpense: 2150000,
              totalPositiveAdjustment: 25000,
              totalNegativeAdjustment: 10000,
            ),
            previousSummary: const MonthlyCashflowSummary(
              totalIncome: 7000000,
              totalExpense: 2500000,
            ),
            expenseByCategory: const [
              CategoryExpenseRow(
                categoryId: 1,
                categoryName: 'Makan & Minum',
                categoryIcon: 'restaurant',
                totalAmount: 1250000,
                transactionCount: 28,
              ),
              CategoryExpenseRow(
                categoryId: 2,
                categoryName: 'Transportasi',
                categoryIcon: 'directions_car',
                totalAmount: 900000,
                transactionCount: 14,
              ),
            ],
            sixMonthTrend: [
              MonthlyTrendRow(
                month: DateTime(2026, 6, 1),
                income: 6500000,
                expense: 2300000,
              ),
              MonthlyTrendRow(
                month: DateTime(2026, 11, 1),
                income: 7500000,
                expense: 2150000,
              ),
            ],
          );

          final bytes = await builder.buildPdfBytes(
            report: report,
            generatedAt: DateTime(2026, 11, 25, 18, 0),
          );

          expect(bytes.length, greaterThan(1000));
          final header = ascii.decode(bytes.sublist(0, 5), allowInvalid: true);
          expect(header, '%PDF-');
        });

    test('Tetap menghasilkan PDF valid saat bulan belum memiliki pengeluaran',
            () async {
          final emptyReport = MonthlyReportData(
            month: DateTime(2026, 12, 1),
            currentSummary: const MonthlyCashflowSummary(
              totalIncome: 0,
              totalExpense: 0,
            ),
            previousSummary: const MonthlyCashflowSummary(
              totalIncome: 0,
              totalExpense: 0,
            ),
            expenseByCategory: const [],
            sixMonthTrend: [
              MonthlyTrendRow(
                month: DateTime(2026, 12, 1),
                income: 0,
                expense: 0,
              ),
            ],
          );

          final tempDir = await Directory.systemTemp.createTemp('catatuang_pdf_');
          addTearDown(() => tempDir.delete(recursive: true));

          const exportService = ReportPdfExportService(builder: builder);
          final result = await exportService.exportMonthlyReportToFile(
            report: emptyReport,
            customDirectory: tempDir,
          );

          final savedFile = File(result.filePath);
          expect(await savedFile.exists(), isTrue);
          expect(result.filePath, endsWith('laporan_catatuang_2026_12.pdf'));
          expect(result.byteLength, greaterThan(800));
        });
  });
}