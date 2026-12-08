import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/services/report_pdf_export_service.dart';
import 'package:catat_uang/presentation/providers/reconciliation_and_report_provider.dart';

class ReportPdfExportState {
  final bool isExporting;
  final PdfExportResult? lastResult;
  final String? errorMessage;

  const ReportPdfExportState({
    this.isExporting = false,
    this.lastResult,
    this.errorMessage,
  });
}

class ReportPdfExportNotifier extends Notifier<ReportPdfExportState> {
  final ReportPdfExportService _service = const ReportPdfExportService();

  @override
  ReportPdfExportState build() => const ReportPdfExportState();

  Future<PdfExportResult?> exportReport(MonthlyReportData report) async {
    state = const ReportPdfExportState(isExporting: true);
    try {
      final result = await _service.exportMonthlyReportToFile(report: report);
      state = ReportPdfExportState(
        isExporting: false,
        lastResult: result,
      );
      return result;
    } catch (e) {
      state = ReportPdfExportState(
        isExporting: false,
        errorMessage: 'Gagal membuat laporan PDF: $e',
      );
      return null;
    }
  }
}

final reportPdfExportProvider =
NotifierProvider<ReportPdfExportNotifier, ReportPdfExportState>(
  ReportPdfExportNotifier.new,
);