import 'package:flutter_test/flutter_test.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';

void main() {
  group('RupiahFormatter - Format Integer Rupiah Tanpa Double', () {
    test('Memformat nol dan nominal ribuan/jutaan/miliaran dengan titik', () {
      expect(RupiahFormatter.format(0), 'Rp0');
      expect(RupiahFormatter.format(500), 'Rp500');
      expect(RupiahFormatter.format(25000), 'Rp25.000');
      expect(RupiahFormatter.format(1250000), 'Rp1.250.000');
      expect(RupiahFormatter.format(5500000000), 'Rp5.500.000.000');
    });

    test('Input digit keypad dan tombol 000 bekerja akurat', () {
      int value = 0;
      // Menekan 000 saat 0 tetap 0
      value = RupiahFormatter.appendDigits(value, '000');
      expect(value, 0);

      // Mengetik 1 -> 2 -> 5 -> 0 -> 000 = 1.250.000
      value = RupiahFormatter.appendDigits(value, '1');
      value = RupiahFormatter.appendDigits(value, '2');
      value = RupiahFormatter.appendDigits(value, '5');
      value = RupiahFormatter.appendDigits(value, '0');
      value = RupiahFormatter.appendDigits(value, '000');

      expect(value, 1250000);
      expect(RupiahFormatter.format(value), 'Rp1.250.000');
    });

    test('Backspace menghapus digit terakhir dengan pembagian bulat', () {
      int value = 1250000;
      value = RupiahFormatter.backspace(value);
      expect(value, 125000);

      value = RupiahFormatter.backspace(5);
      expect(value, 0);
    });
  });
}