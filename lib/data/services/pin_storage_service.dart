import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:catat_uang/domain/entities/security_models.dart';
import 'package:catat_uang/domain/services/pin_security_service.dart';

class StoredPinCredentials {
  final String hashHex;
  final String saltHex;
  final int pinLength;

  const StoredPinCredentials({
    required this.hashHex,
    required this.saltHex,
    required this.pinLength,
  });
}

class PinStorageService {
  PinStorageService._();

  static final PinStorageService instance = PinStorageService._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const String _keyDbCipherHex = 'catatuang_db_cipher_hex_v1';
  static const String _keyPinEnabled = 'catatuang_pin_enabled_v1';
  static const String _keyPinHash = 'catatuang_pin_hash_v1';
  static const String _keyPinSalt = 'catatuang_pin_salt_v1';
  static const String _keyPinLength = 'catatuang_pin_length_v1';
  static const String _keyFailedAttempts = 'catatuang_pin_failed_attempts_v1';
  static const String _keyLockoutUntil = 'catatuang_pin_lockout_until_v1';
  static const String _keyBiometricEnabled = 'catatuang_biometric_enabled_v1';

  final PinSecurityService _securityService = const PinSecurityService();

  Future<bool> loadBiometricPreference() async {
    final raw = await _storage.read(key: _keyBiometricEnabled);
    return raw == 'true';
  }

  Future<void> saveBiometricPreference(bool enabled) async {
    await _storage.write(key: _keyBiometricEnabled, value: enabled ? 'true' : 'false');
  }

  /// Mengambil kunci enkripsi 256-bit untuk SQLCipher dari Android Keystore,
  /// atau membuatkannya secara otomatis jika belum pernah dibuat.
  Future<String> getOrCreateDatabaseHexKey() async {
    final existing = await _storage.read(key: _keyDbCipherHex);
    if (existing != null && existing.length == 64) {
      return existing;
    }

    final generated = _securityService.generateDatabaseHexKey();
    await _storage.write(key: _keyDbCipherHex, value: generated);
    return generated;
  }

  Future<PinSecurityConfig> loadConfig() async {
    final enabledRaw = await _storage.read(key: _keyPinEnabled);
    final isEnabled = enabledRaw == 'true';
    if (!isEnabled) {
      return const PinSecurityConfig.disabled();
    }

    final lengthRaw = await _storage.read(key: _keyPinLength);
    final failedRaw = await _storage.read(key: _keyFailedAttempts);
    final lockoutRaw = await _storage.read(key: _keyLockoutUntil);

    return PinSecurityConfig(
      isEnabled: true,
      pinLength: int.tryParse(lengthRaw ?? '') ?? 6,
      failedAttempts: int.tryParse(failedRaw ?? '') ?? 0,
      lockoutUntil:
      lockoutRaw != null ? DateTime.tryParse(lockoutRaw) : null,
    );
  }

  Future<StoredPinCredentials?> loadCredentials() async {
    final enabledRaw = await _storage.read(key: _keyPinEnabled);
    if (enabledRaw != 'true') return null;

    final hash = await _storage.read(key: _keyPinHash);
    final salt = await _storage.read(key: _keyPinSalt);
    final lenRaw = await _storage.read(key: _keyPinLength);

    if (hash == null || salt == null || hash.isEmpty || salt.isEmpty) {
      return null;
    }

    return StoredPinCredentials(
      hashHex: hash,
      saltHex: salt,
      pinLength: int.tryParse(lenRaw ?? '') ?? 6,
    );
  }

  Future<void> saveNewPin(String rawPin) async {
    final record = _securityService.hashPin(pin: rawPin);
    await _storage.write(key: _keyPinEnabled, value: 'true');
    await _storage.write(key: _keyPinHash, value: record.hashHex);
    await _storage.write(key: _keyPinSalt, value: record.saltHex);
    await _storage.write(
      key: _keyPinLength,
      value: record.pinLength.toString(),
    );
    await resetLockoutState();
  }

  Future<void> disablePin() async {
    await _storage.write(key: _keyPinEnabled, value: 'false');
    await _storage.delete(key: _keyPinHash);
    await _storage.delete(key: _keyPinSalt);
    await _storage.delete(key: _keyPinLength);
    await resetLockoutState();
  }

  Future<void> saveLockoutState({
    required int failedAttempts,
    DateTime? lockoutUntil,
  }) async {
    await _storage.write(
      key: _keyFailedAttempts,
      value: failedAttempts.toString(),
    );
    if (lockoutUntil != null) {
      await _storage.write(
        key: _keyLockoutUntil,
        value: lockoutUntil.toIso8601String(),
      );
    } else {
      await _storage.delete(key: _keyLockoutUntil);
    }
  }

  Future<void> resetLockoutState() async {
    await _storage.delete(key: _keyFailedAttempts);
    await _storage.delete(key: _keyLockoutUntil);
  }
}