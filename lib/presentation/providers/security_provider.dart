import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/data/database/encrypted_database_opener.dart';
import 'package:catat_uang/data/services/pin_storage_service.dart';
import 'package:catat_uang/domain/services/pin_security_service.dart';

class AppSecurityState {
  final bool isInitialized;
  final bool isPinEnabled;
  final bool isLocked;
  final int pinLength;
  final int failedAttempts;
  final DateTime? lockoutUntil;
  final String? errorMessage;
  final bool isDatabaseEncrypted;

  const AppSecurityState({
    this.isInitialized = false,
    this.isPinEnabled = false,
    this.isLocked = false,
    this.pinLength = 6,
    this.failedAttempts = 0,
    this.lockoutUntil,
    this.errorMessage,
    this.isDatabaseEncrypted = false,
  });

  bool isLockedOutAt(DateTime now) {
    if (lockoutUntil == null) return false;
    return now.isBefore(lockoutUntil!);
  }

  int remainingLockoutSeconds(DateTime now) {
    if (lockoutUntil == null) return 0;
    final diff = lockoutUntil!.difference(now).inSeconds;
    return diff > 0 ? diff + 1 : 0;
  }

  AppSecurityState copyWith({
    bool? isInitialized,
    bool? isPinEnabled,
    bool? isLocked,
    int? pinLength,
    int? failedAttempts,
    DateTime? lockoutUntil,
    bool clearLockout = false,
    String? errorMessage,
    bool clearError = false,
    bool? isDatabaseEncrypted,
  }) {
    return AppSecurityState(
      isInitialized: isInitialized ?? this.isInitialized,
      isPinEnabled: isPinEnabled ?? this.isPinEnabled,
      isLocked: isLocked ?? this.isLocked,
      pinLength: pinLength ?? this.pinLength,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockoutUntil: clearLockout ? null : (lockoutUntil ?? this.lockoutUntil),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isDatabaseEncrypted: isDatabaseEncrypted ?? this.isDatabaseEncrypted,
    );
  }
}

class AppSecurityNotifier extends Notifier<AppSecurityState> {
  final PinStorageService _storage = PinStorageService.instance;
  final PinSecurityService _security = const PinSecurityService();

  static const int maxAttemptsBeforeCooldown = 5;
  static const Duration cooldownDuration = Duration(seconds: 30);

  @override
  AppSecurityState build() {
    Future.microtask(_loadInitialState);
    return AppSecurityState(
      isDatabaseEncrypted: EncryptedDatabaseOpener.isEncryptionReady,
    );
  }

  Future<void> _loadInitialState() async {
    final config = await _storage.loadConfig();
    state = AppSecurityState(
      isInitialized: true,
      isPinEnabled: config.isEnabled,
      // Jika PIN aktif, aplikasi otomatis terkunci saat pertama dibuka
      isLocked: config.isEnabled,
      pinLength: config.pinLength,
      failedAttempts: config.failedAttempts,
      lockoutUntil: config.lockoutUntil,
      isDatabaseEncrypted: EncryptedDatabaseOpener.isEncryptionReady,
    );
  }

  /// Mengunci aplikasi ketika kembali dari background atau diminta manual.
  void lockIfEnabled() {
    if (state.isPinEnabled && !state.isLocked) {
      state = state.copyWith(isLocked: true, clearError: true);
    }
  }

  /// Memverifikasi PIN pada layar kunci.
  Future<bool> unlockWithPin(String inputPin) async {
    final now = DateTime.now();
    if (state.isLockedOutAt(now)) {
      final secs = state.remainingLockoutSeconds(now);
      state = state.copyWith(
        errorMessage: 'Terlalu banyak percobaan. Coba lagi dalam $secs detik.',
      );
      return false;
    }

    final creds = await _storage.loadCredentials();
    if (creds == null) {
      state = state.copyWith(
        isPinEnabled: false,
        isLocked: false,
        clearError: true,
      );
      return true;
    }

    final isValid = _security.verifyPin(
      inputPin: inputPin,
      storedHashHex: creds.hashHex,
      storedSaltHex: creds.saltHex,
    );

    if (isValid) {
      await _storage.resetLockoutState();
      state = state.copyWith(
        isLocked: false,
        failedAttempts: 0,
        clearLockout: true,
        clearError: true,
      );
      return true;
    }

    final nextAttempts = state.failedAttempts + 1;
    DateTime? nextLockout;
    String message;

    if (nextAttempts >= maxAttemptsBeforeCooldown) {
      nextLockout = now.add(cooldownDuration);
      message =
      'PIN salah $nextAttempts kali. Tunggu ${cooldownDuration.inSeconds} detik.';
    } else {
      final sisa = maxAttemptsBeforeCooldown - nextAttempts;
      message = 'PIN salah. Sisa $sisa percobaan sebelum jeda keamanan.';
    }

    await _storage.saveLockoutState(
      failedAttempts: nextAttempts,
      lockoutUntil: nextLockout,
    );

    state = state.copyWith(
      failedAttempts: nextAttempts,
      lockoutUntil: nextLockout,
      errorMessage: message,
    );
    return false;
  }

  /// Mengaktifkan PIN baru (4-6 digit) dan menyimpannya dalam bentuk hash PBKDF2.
  Future<void> enableNewPin(String newPin) async {
    await _storage.saveNewPin(newPin);
    state = state.copyWith(
      isPinEnabled: true,
      isLocked: false,
      pinLength: newPin.length,
      failedAttempts: 0,
      clearLockout: true,
      clearError: true,
    );
  }

  /// Mengubah PIN yang sudah aktif setelah memverifikasi PIN lama.
  Future<bool> changePin({
    required String oldPin,
    required String newPin,
  }) async {
    final creds = await _storage.loadCredentials();
    if (creds == null) {
      await enableNewPin(newPin);
      return true;
    }

    final oldValid = _security.verifyPin(
      inputPin: oldPin,
      storedHashHex: creds.hashHex,
      storedSaltHex: creds.saltHex,
    );
    if (!oldValid) {
      return false;
    }

    await _storage.saveNewPin(newPin);
    state = state.copyWith(
      isPinEnabled: true,
      pinLength: newPin.length,
      failedAttempts: 0,
      clearLockout: true,
      clearError: true,
    );
    return true;
  }

  /// Menonaktifkan kunci PIN setelah memverifikasi PIN saat ini.
  Future<bool> disablePinWithVerification(String currentPin) async {
    final creds = await _storage.loadCredentials();
    if (creds == null) {
      await _storage.disablePin();
      state = state.copyWith(
        isPinEnabled: false,
        isLocked: false,
        clearLockout: true,
        clearError: true,
      );
      return true;
    }

    final valid = _security.verifyPin(
      inputPin: currentPin,
      storedHashHex: creds.hashHex,
      storedSaltHex: creds.saltHex,
    );
    if (!valid) {
      return false;
    }

    await _storage.disablePin();
    state = state.copyWith(
      isPinEnabled: false,
      isLocked: false,
      failedAttempts: 0,
      clearLockout: true,
      clearError: true,
    );
    return true;
  }

  void forceUnlockForTesting() {
    state = state.copyWith(
      isLocked: false,
      failedAttempts: 0,
      clearLockout: true,
      clearError: true,
    );
  }
}

final appSecurityProvider =
NotifierProvider<AppSecurityNotifier, AppSecurityState>(
  AppSecurityNotifier.new,
);