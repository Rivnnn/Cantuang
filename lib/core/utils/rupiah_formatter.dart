class RupiahFormatter {
  RupiahFormatter._();

  // Batas maksimal Rp999.999.999.999 (aman di dalam integer 64-bit Dart)
  static const int maxAmount = 999999999999;

  /// Memformat bilangan bulat Rupiah dengan pemisah titik ribuan (contoh: Rp1.250.000).
  /// Menggunakan operasi string & int murni tanpa double.
  static String format(int amount) {
    if (amount == 0) return 'Rp0';
    final isNegative = amount < 0;
    final digits = amount.abs().toString();
    final grouped = _groupThousands(digits);
    return isNegative ? '-Rp$grouped' : 'Rp$grouped';
  }

  /// Memformat angka tanpa awalan 'Rp' (contoh: 1.250.000).
  static String formatNumberOnly(int amount) {
    if (amount == 0) return '0';
    final isNegative = amount < 0;
    final digits = amount.abs().toString();
    final grouped = _groupThousands(digits);
    return isNegative ? '-$grouped' : grouped;
  }

  /// Menambahkan digit dari keypad ('0'..'9' atau '000') ke nominal int saat ini.
  static int appendDigits(int currentAmount, String digits) {
    if (digits.isEmpty) return currentAmount;

    if (digits == '000') {
      if (currentAmount == 0) return 0;
      final next = currentAmount * 1000;
      return next > maxAmount ? currentAmount : next;
    }

    final parsedDigit = int.tryParse(digits);
    if (parsedDigit == null || parsedDigit < 0 || parsedDigit > 9) {
      return currentAmount;
    }

    final next = (currentAmount * 10) + parsedDigit;
    return next > maxAmount ? currentAmount : next;
  }

  /// Menghapus 1 digit terakhir (backspace) menggunakan pembagian bulat.
  static int backspace(int currentAmount) {
    if (currentAmount <= 0) return 0;
    return currentAmount ~/ 10;
  }

  /// Mengubah teks berformat (misal '1.250.000') menjadi int Rupiah.
  static int parseDigitsOnly(String rawText) {
    final cleaned = rawText.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return 0;
    final value = int.tryParse(cleaned) ?? 0;
    return value > maxAmount ? maxAmount : value;
  }

  static String _groupThousands(String digits) {
    final buffer = StringBuffer();
    final length = digits.length;
    for (int i = 0; i < length; i++) {
      final remaining = length - i;
      if (i > 0 && remaining % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}