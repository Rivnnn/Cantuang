import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:catat_uang/domain/entities/security_models.dart';

class PinHashRecord {
  final String hashHex;
  final String saltHex;
  final int pinLength;

  const PinHashRecord({
    required this.hashHex,
    required this.saltHex,
    required this.pinLength,
  });
}

class PinSecurityService {
  const PinSecurityService();

  static const int minPinLength = 4;
  static const int maxPinLength = 6;
  static const int pbkdf2Iterations = 50000;
  static const int derivedKeyLengthBytes = 32; // 256-bit
  static const int saltLengthBytes = 16; // 128-bit

  /// Memvalidasi bahwa PIN terdiri dari 4 sampai 6 karakter angka murni (`0-9`).
  PinValidationResult validatePinFormat(String pin) {
    if (pin.length < minPinLength || pin.length > maxPinLength) {
      return const PinValidationResult.invalid(
        'PIN harus terdiri dari 4 hingga 6 digit angka.',
      );
    }
    if (!RegExp(r'^\d+$').hasMatch(pin)) {
      return const PinValidationResult.invalid(
        'PIN hanya boleh berisi angka (0-9).',
      );
    }
    return const PinValidationResult.valid();
  }

  /// Menghasilkan salt acak 16-byte menggunakan sumber keacakan kriptografis.
  String generateRandomSaltHex() {
    final random = Random.secure();
    final bytes = Uint8List.fromList(
      List<int>.generate(saltLengthBytes, (_) => random.nextInt(256)),
    );
    return _bytesToHex(bytes);
  }

  /// Menghasilkan kunci 256-bit (64 karakter hex) acak untuk enkripsi database SQLCipher.
  String generateDatabaseHexKey() {
    final random = Random.secure();
    final bytes = Uint8List.fromList(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    return _bytesToHex(bytes);
  }

  /// Menghitung hash PIN menggunakan PBKDF2-HMAC-SHA256 dengan salt unik.
  PinHashRecord hashPin({
    required String pin,
    String? customSaltHex,
  }) {
    final validation = validatePinFormat(pin);
    if (!validation.isValid) {
      throw ArgumentError(validation.errorMessage);
    }

    final saltHex = customSaltHex ?? generateRandomSaltHex();
    final saltBytes = _hexToBytes(saltHex);
    final pinBytes = utf8.encode(pin);

    final derivedBytes = _pbkdf2HmacSha256(
      password: pinBytes,
      salt: saltBytes,
      iterations: pbkdf2Iterations,
      keyLength: derivedKeyLengthBytes,
    );

    return PinHashRecord(
      hashHex: _bytesToHex(derivedBytes),
      saltHex: saltHex,
      pinLength: pin.length,
    );
  }

  /// Memverifikasi kecocokan PIN yang dimasukkan pengguna secara constant-time.
  bool verifyPin({
    required String inputPin,
    required String storedHashHex,
    required String storedSaltHex,
  }) {
    final validation = validatePinFormat(inputPin);
    if (!validation.isValid) {
      return false;
    }

    try {
      final candidate = hashPin(
        pin: inputPin,
        customSaltHex: storedSaltHex,
      );
      final expectedBytes = _hexToBytes(storedHashHex);
      final actualBytes = _hexToBytes(candidate.hashHex);
      return _constantTimeEquals(expectedBytes, actualBytes);
    } catch (_) {
      return false;
    }
  }

  List<int> _pbkdf2HmacSha256({
    required List<int> password,
    required List<int> salt,
    required int iterations,
    required int keyLength,
  }) {
    final hmac = Hmac(sha256, password);
    const hashLen = 32; // output SHA-256 = 32 byte
    final blockCount = (keyLength + hashLen - 1) ~/ hashLen;
    final derived = <int>[];

    for (int blockIndex = 1; blockIndex <= blockCount; blockIndex++) {
      final blockBytes = Uint8List(4)
        ..[0] = (blockIndex >> 24) & 0xff
        ..[1] = (blockIndex >> 16) & 0xff
        ..[2] = (blockIndex >> 8) & 0xff
        ..[3] = blockIndex & 0xff;

      final saltWithIndex = Uint8List(salt.length + 4)
        ..setAll(0, salt)
        ..setAll(salt.length, blockBytes);

      var u = hmac.convert(saltWithIndex).bytes;
      final t = List<int>.from(u);

      for (int i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (int j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }

      derived.addAll(t);
    }

    return derived.sublist(0, keyLength);
  }

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  String _bytesToHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final b in bytes) {
      buffer.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  List<int> _hexToBytes(String hex) {
    final clean = hex.trim();
    if (clean.length.isOdd) {
      throw const FormatException('Panjang string hex tidak valid.');
    }
    return List<int>.generate(clean.length ~/ 2, (i) {
      final part = clean.substring(i * 2, i * 2 + 2);
      return int.parse(part, radix: 16);
    });
  }
}