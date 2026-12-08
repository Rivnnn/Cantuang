import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class CsvFileStorageService {
  static const MethodChannel _channel =
      MethodChannel('catat_uang/file_downloader');

  const CsvFileStorageService();

  Future<Directory> getExportDirectory() async {
    final baseDir = await getApplicationDocumentsDirectory();
    final exportDir = Directory('${baseDir.path}/cantuang_exports');
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    return exportDir;
  }

  /// Menyimpan konten CSV ke folder Download publik Android dan membuka pemilih aplikasi/pemutar CSV.
  Future<File> saveExportCsv(String csvContent) async {
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final fileName = 'cantuang_transaksi_$stamp.csv';

    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/$fileName');
    await tempFile.writeAsString(csvContent, flush: true);

    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod<void>('downloadAndOpenPdf', <String, dynamic>{
          'filePath': tempFile.path,
          'fileName': fileName,
          'mimeType': 'text/csv',
        });
      } catch (_) {}
    }

    final localDir = await getExportDirectory();
    final localFile = File('${localDir.path}/$fileName');
    return tempFile.copy(localFile.path);
  }

  /// Mengambil daftar file .csv yang tersedia di folder ekspor aplikasi, urut terbaru.
  Future<List<File>> listAvailableCsvFiles() async {
    final dir = await getExportDirectory();
    final entities = await dir.list().toList();
    final csvFiles = entities
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.csv'))
        .toList();

    csvFiles.sort(
      (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
    );
    return csvFiles;
  }

  /// Membaca isi file CSV dari path lokal.
  Future<String> readCsvFromPath(String filePath) async {
    final file = File(filePath.trim());
    if (!await file.exists()) {
      throw FileSystemException('File tidak ditemukan', filePath);
    }
    return file.readAsString();
  }
}
