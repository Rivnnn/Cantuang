import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/presentation/providers/reconciliation_and_report_provider.dart';

class MonthlyReportPdfBuilder {
  const MonthlyReportPdfBuilder();

  /// Menyusun dokumen PDF A4 dari [MonthlyReportData] dengan font PlusJakartaSans.
  Future<Uint8List> buildPdfBytes({
    required MonthlyReportData report,
    DateTime? generatedAt,
  }) async {
    pw.Font regularFont;
    pw.Font boldFont;

    try {
      final regData =
          await rootBundle.load('assets/fonts/PlusJakartaSans-Regular.ttf');
      final boldData =
          await rootBundle.load('assets/fonts/PlusJakartaSans-Bold.ttf');
      regularFont = pw.Font.ttf(regData);
      boldFont = pw.Font.ttf(boldData);
    } catch (_) {
      regularFont = pw.Font.helvetica();
      boldFont = pw.Font.helveticaBold();
    }

    final doc = pw.Document(
      title: 'Laporan Keuangan Bulanan - cantuang',
      author: 'cantuang',
    );

    final periodLabel = DateFormat('MMMM yyyy', 'id_ID').format(report.month);
    final printedAt = DateFormat('dd/MM/yyyy HH:mm')
        .format(generatedAt ?? DateTime.now());

    final income = report.currentSummary.totalIncome;
    final expense = report.currentSummary.totalExpense;
    final net = report.currentSummary.netCashflow;
    final posAdj = report.currentSummary.totalPositiveAdjustment;
    final negAdj = report.currentSummary.totalNegativeAdjustment;

    final diffPrev = report.expenseDiffFromPrevious;
    final pctPrev = report.expenseChangePercentFromPrevious;
    final comparisonText = pctPrev == null
        ? 'Belum ada data pengeluaran bulan lalu sebagai pembanding.'
        : diffPrev == 0
            ? 'Pengeluaran sama persis dengan bulan lalu.'
            : diffPrev < 0
                ? 'Turun ${RupiahFormatter.format(diffPrev.abs())} (${pctPrev.abs()}%) dibanding bulan lalu.'
                : 'Naik ${RupiahFormatter.format(diffPrev)} (+$pctPrev%) dibanding bulan lalu.';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 10),
          child: pw.Text(
            'cantuang - Halaman ${context.pageNumber} dari ${context.pagesCount}',
            style: pw.TextStyle(
              font: regularFont,
              fontSize: 9,
              color: PdfColors.grey600,
            ),
          ),
        ),
        build: (context) => <pw.Widget>[
          // Header Laporan
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColors.blue50,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: PdfColors.blue200),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'LAPORAN KEUANGAN BULANAN',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontSize: 15,
                        color: PdfColors.blue900,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Periode: $periodLabel',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontSize: 11,
                        color: PdfColors.blue800,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'cantuang',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontSize: 13,
                        color: PdfColors.blue900,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Dicetak: $printedAt',
                      style: pw.TextStyle(
                        font: regularFont,
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 18),

          // 1. Ringkasan Arus Kas
          _sectionTitle('1. Ringkasan Arus Kas', boldFont),
          pw.SizedBox(height: 6),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.7),
            columnWidths: const {
              0: pw.FlexColumnWidth(2),
              1: pw.FlexColumnWidth(2),
            },
            children: [
              _summaryRow(
                label: 'Total Pemasukan',
                value: RupiahFormatter.format(income),
                regularFont: regularFont,
                boldFont: boldFont,
                valueColor: PdfColors.green800,
              ),
              _summaryRow(
                label: 'Total Pengeluaran',
                value: RupiahFormatter.format(expense),
                regularFont: regularFont,
                boldFont: boldFont,
                valueColor: PdfColors.red800,
              ),
              _summaryRow(
                label: 'Arus Kas Bersih',
                value:
                    '${net >= 0 ? '+' : '-'}${RupiahFormatter.format(net.abs())}',
                regularFont: regularFont,
                boldFont: boldFont,
                valueColor: net >= 0 ? PdfColors.blue900 : PdfColors.red800,
                isHighlighted: true,
              ),
              _summaryRow(
                label: 'Perbandingan Bulan Lalu',
                value: comparisonText,
                regularFont: regularFont,
                boldFont: regularFont,
              ),
              if (posAdj > 0 || negAdj > 0)
                _summaryRow(
                  label: 'Penyesuaian Rekonsiliasi',
                  value:
                      '+${RupiahFormatter.format(posAdj)} / -${RupiahFormatter.format(negAdj)}',
                  regularFont: regularFont,
                  boldFont: regularFont,
                ),
            ],
          ),

          pw.SizedBox(height: 18),

          // 2. Rincian Pengeluaran per Kategori
          _sectionTitle('2. Rincian Pengeluaran per Kategori', boldFont),
          pw.SizedBox(height: 6),
          if (report.expenseByCategory.isEmpty || expense == 0)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                'Belum ada pengeluaran tercatat pada periode $periodLabel.',
                style: pw.TextStyle(
                  font: regularFont,
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.7),
              columnWidths: const {
                0: pw.FixedColumnWidth(28),
                1: pw.FlexColumnWidth(3),
                2: pw.FlexColumnWidth(2),
                3: pw.FlexColumnWidth(1.5),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell('#', boldFont, alignRight: false),
                    _cell('Kategori', boldFont),
                    _cell('Total Pengeluaran', boldFont, alignRight: true),
                    _cell('Porsi', boldFont, alignRight: true),
                  ],
                ),
                ...report.expenseByCategory.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final cat = entry.value;
                  final sharePercent = report.categorySharePercent(cat.amount);
                  return pw.TableRow(
                    children: [
                      _cell('$idx', regularFont, alignRight: false),
                      _cell(cat.categoryName, regularFont),
                      _cell(
                        RupiahFormatter.format(cat.amount),
                        regularFont,
                        alignRight: true,
                      ),
                      _cell('$sharePercent%', regularFont, alignRight: true),
                    ],
                  );
                }),
              ],
            ),

          pw.SizedBox(height: 18),

          // 3. Tren 6 Bulan Terakhir
          _sectionTitle('3. Tren Arus Kas 6 Bulan Terakhir', boldFont),
          pw.SizedBox(height: 6),
          if (report.sixMonthTrend.isEmpty)
            pw.Text(
              'Belum ada tren histori.',
              style: pw.TextStyle(font: regularFont, fontSize: 10),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.7),
              columnWidths: const {
                0: pw.FlexColumnWidth(2),
                1: pw.FlexColumnWidth(2),
                2: pw.FlexColumnWidth(2),
                3: pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell('Bulan', boldFont),
                    _cell('Pemasukan', boldFont, alignRight: true),
                    _cell('Pengeluaran', boldFont, alignRight: true),
                    _cell('Net', boldFont, alignRight: true),
                  ],
                ),
                ...report.sixMonthTrend.map((trend) {
                  final label = DateFormat('MMM yyyy', 'id_ID').format(trend.month);
                  final netTrend = trend.totalIncome - trend.totalExpense;
                  return pw.TableRow(
                    children: [
                      _cell(label, regularFont),
                      _cell(
                        RupiahFormatter.format(trend.totalIncome),
                        regularFont,
                        alignRight: true,
                      ),
                      _cell(
                        RupiahFormatter.format(trend.totalExpense),
                        regularFont,
                        alignRight: true,
                      ),
                      _cell(
                        '${netTrend >= 0 ? '+' : '-'}${RupiahFormatter.format(netTrend.abs())}',
                        boldFont,
                        alignRight: true,
                      ),
                    ],
                  );
                }),
              ],
            ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _sectionTitle(String text, pw.Font font) {
    return pw.Text(
      text,
      style: pw.TextStyle(
        font: font,
        fontSize: 12,
        color: PdfColors.blue900,
      ),
    );
  }

  pw.TableRow _summaryRow({
    required String label,
    required String value,
    required pw.Font regularFont,
    required pw.Font boldFont,
    PdfColor? valueColor,
    bool isHighlighted = false,
  }) {
    return pw.TableRow(
      decoration: isHighlighted
          ? const pw.BoxDecoration(color: PdfColors.blue50)
          : null,
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: pw.Text(
            label,
            style: pw.TextStyle(
              font: regularFont,
              fontSize: 10,
              color: PdfColors.grey900,
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: pw.Text(
            value,
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              font: boldFont,
              fontSize: 10,
              color: valueColor ?? PdfColors.grey900,
            ),
          ),
        ),
      ],
    );
  }

  pw.Widget _cell(
    String text,
    pw.Font font, {
    bool alignRight = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Text(
        text,
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          font: font,
          fontSize: 9.5,
          color: PdfColors.grey900,
        ),
      ),
    );
  }
}
