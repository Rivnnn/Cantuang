import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

class BackupCryptoException implements Exception {
  final String message;
  const BackupCryptoException(this.message);

  @override
  String toString() => message;
}

class EncryptedBackupCrypto {
  const EncryptedBackupCrypto();

  static const String magicHeader = 'CATATUANG_BAK_V1';
  static const int minPasswordLength = 6;
  static const int pbkdf2Iterations = 50000;
  static const int saltBytesLength = 16;
  static const int ivBytesLength = 16;

  /// Mengenkripsi string JSON [plainJson] menggunakan [password] dengan pola
  /// Encrypt-then-MAC (PBKDF2-HMAC-SHA256 -> SHA256-CTR + HMAC-SHA256).
  String encryptPayload({
    required String plainJson,
    required String password,
    int schemaVersion = 2,
    DateTime? createdAt,
  }) {
    if (password.length < minPasswordLength) {
      throw const BackupCryptoException(
        'Kata sandi cadangan minimal 6 karakter.',
      );
    }

    final salt = _randomBytes(saltBytesLength);
    final iv = _randomBytes(ivBytesLength);
    final derived = _deriveKeyMaterial(
      password: utf8.encode(password),
      salt: salt,
      iterations: pbkdf2Iterations,
      length: 64,
    );

    final encKey = derived.sublist(0, 32);
    final macKey = derived.sublist(32, 64);

    final plainBytes = Uint8List.fromList(utf8.encode(plainJson));
    final cipherBytes = _applyCtrKeystream(
      input: plainBytes,
      encKey: encKey,
      iv: iv,
    );

    final macInput = Uint8List(salt.length + iv.length + cipherBytes.length)
      ..setAll(0, salt)
      ..setAll(salt.length, iv)
      ..setAll(salt.length + iv.length, cipherBytes);
    final macBytes = Hmac(sha256, macKey).convert(macInput).bytes;

    final envelope = <String, dynamic>{
      'magic': magicHeader,
      'createdAt': (createdAt ?? DateTime.now()).toUtc().toIso8601String(),
      'schemaVersion': schemaVersion,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': pbkdf2Iterations,
      'saltHex': _bytesToHex(salt),
      'ivHex': _bytesToHex(iv),
      'ciphertextBase64': base64Encode(cipherBytes),
      'macHex': _bytesToHex(macBytes),
    };

    return const JsonEncoder.withIndent('  ').convert(envelope);
  }

  /// Memverifikasi integritas HMAC dan mendekripsi berkas cadangan [envelopeJson].
  String decryptPayload({
    required String envelopeJson,
    required String password,
  }) {
    if (password.isEmpty) {
      throw const BackupCryptoException('Kata sandi cadangan wajib diisi.');
    }

    final Map<String, dynamic> envelope;
    try {
      final decoded = jsonDecode(envelopeJson);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Struktur envelope bukan objek JSON.');
      }
      envelope = decoded;
    } catch (_) {
      throw const BackupCryptoException(
        'Format berkas cadangan tidak dikenali atau rusak.',
      );
    }

    if (envelope['magic'] != magicHeader) {
      throw const BackupCryptoException(
        'Berkas ini bukan cadangan CatatUang yang valid.',
      );
    }

    final iterations = envelope['iterations'];
    final saltHex = envelope['saltHex'];
    final ivHex = envelope['ivHex'];
    final ciphertextBase64 = envelope['ciphertextBase64'];
    final macHex = envelope['macHex'];

    if (iterations is! int ||
        iterations <= 0 ||
        saltHex is! String ||
        ivHex is! String ||
        ciphertextBase64 is! String ||
        macHex is! String) {
      throw const BackupCryptoException(
        'Metadata enkripsi pada berkas cadangan tidak lengkap.',
      );
    }

    final Uint8List salt;
    final Uint8List iv;
    final Uint8List cipherBytes;
    final Uint8List storedMac;
    try {
      salt = _hexToBytes(saltHex);
      iv = _hexToBytes(ivHex);
      cipherBytes = Uint8List.fromList(base64Decode(ciphertextBase64));
      storedMac = _hexToBytes(macHex);
    } catch (_) {
      throw const BackupCryptoException(
        'Data terenkripsi pada berkas cadangan mengalami kerusakan.',
      );
    }

    final derived = _deriveKeyMaterial(
      password: utf8.encode(password),
      salt: salt,
      iterations: iterations,
      length: 64,
    );
    final encKey = derived.sublist(0, 32);
    final macKey = derived.sublist(32, 64);

    final macInput = Uint8List(salt.length + iv.length + cipherBytes.length)
      ..setAll(0, salt)
      ..setAll(salt.length, iv)
      ..setAll(salt.length + iv.length, cipherBytes);
    final expectedMac = Hmac(sha256, macKey).convert(macInput).bytes;

    if (!_constantTimeEquals(expectedMac, storedMac)) {
      throw const BackupCryptoException(
        'Kata sandi salah atau isi berkas cadangan telah berubah.',
      );
    }

    final plainBytes = _applyCtrKeystream(
      input: cipherBytes,
      encKey: encKey,
      iv: iv,
    );

    try {
      return utf8.decode(plainBytes);
    } catch (_) {
      throw const BackupCryptoException(
        'Gagal membaca isi data setelah dekripsi.',
      );
    }
  }

  Uint8List _applyCtrKeystream({
    required Uint8List input,
    required List<int> encKey,
    required Uint8List iv,
  }) {
    final output = Uint8List(input.length);
    final hmac = Hmac(sha256, encKey);
    const blockSize = 32;
    final totalBlocks = (input.length + blockSize - 1) ~/ blockSize;

    for (int counter = 0; counter < totalBlocks; counter++) {
      final counterBytes = Uint8List(4)
        ..[0] = (counter >> 24) & 0xff
        ..[1] = (counter >> 16) & 0xff
        ..[2] = (counter >> 8) & 0xff
        ..[3] = counter & 0xff;

      final blockInput = Uint8List(iv.length + 4)
        ..setAll(0, iv)
        ..setAll(iv.length, counterBytes);
      final keystream = hmac.convert(blockInput).bytes;

      final start = counter * blockSize;
      final end = min(start + blockSize, input.length);
      for (int i = start; i < end; i++) {
        output[i] = input[i] ^ keystream[i - start];
      }
    }

    return output;
  }

  Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  List<int> _deriveKeyMaterial({
    required List<int> password,
    required List<int> salt,
    required int iterations,
    required int length,
  }) {
    final hmac = Hmac(sha256, password);
    const hashLen = 32;
    final blockCount = (length + hashLen - 1) ~/ hashLen;
    final out = <int>[];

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
      out.addAll(t);
    }

    return out.sublist(0, length);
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
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  Uint8List _hexToBytes(String hex) {
    final clean = hex.trim();
    if (clean.length.isOdd) {
      throw const FormatException('String hex tidak valid.');
    }
    return Uint8List.fromList(
      List<int>.generate(clean.length ~/ 2, (i) {
        return int.parse(clean.substring(i * 2, i * 2 + 2), radix: 16);
      }),
    );
  }
}