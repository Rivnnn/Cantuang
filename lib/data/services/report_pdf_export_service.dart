import 'dart:io';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:catat_uang/domain/services/monthly_report_pdf_builder.dart';
import 'package:catat_uang/presentation/providers/reconciliation_and_report_provider.dart';

class PdfExportResult {
  final String filePath;
  final String fileName;
  final int byteLength;

  const PdfExportResult({
    required this.filePath,
    required this.fileName,
    required this.byteLength,
  });
}

class ReportPdfExportService {
  static const MethodChannel _channel =
      MethodChannel('catat_uang/file_downloader');

  final MonthlyReportPdfBuilder _builder;

  const ReportPdfExportService({
    MonthlyReportPdfBuilder builder = const MonthlyReportPdfBuilder(),
  }) : _builder = builder;

  Future<PdfExportResult> exportMonthlyReportToFile({
    required MonthlyReportData report,
    Directory? customDirectory,
  }) async {
    final bytes = await _builder.buildPdfBytes(report: report);
    final monthSlug = DateFormat('yyyy_MM').format(report.month);
    final fileName = 'Laporan_Cantuang_$monthSlug.pdf';

    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/$fileName');
    await tempFile.writeAsBytes(bytes, flush: true);

    await openOrSharePdf(filePath: tempFile.path, fileName: fileName);

    return PdfExportResult(
      filePath: tempFile.path,
      fileName: fileName,
      byteLength: bytes.length,
    );
  }

  Future<void> openOrSharePdf({
    required String filePath,
    required String fileName,
    String mimeType = 'application/pdf',
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('downloadAndOpenPdf', <String, dynamic>{
        'filePath': filePath,
        'fileName': fileName,
        'mimeType': mimeType,
      });
    } catch (_) {
      // Tetap aman jika dipanggil di lingkungan pengujian unit
    }
  }
}
