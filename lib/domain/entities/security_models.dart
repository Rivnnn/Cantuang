class PinValidationResult {
  final bool isValid;
  final String? errorMessage;

  const PinValidationResult.valid()
      : isValid = true,
        errorMessage = null;

  const PinValidationResult.invalid(this.errorMessage) : isValid = false;
}

class PinSecurityConfig {
  final bool isEnabled;
  final int pinLength; // 4, 5, atau 6 digit
  final int failedAttempts;
  final DateTime? lockoutUntil;

  const PinSecurityConfig({
    required this.isEnabled,
    this.pinLength = 6,
    this.failedAttempts = 0,
    this.lockoutUntil,
  });

  const PinSecurityConfig.disabled()
      : isEnabled = false,
        pinLength = 6,
        failedAttempts = 0,
        lockoutUntil = null;

  bool isLockedOutAt(DateTime now) {
    if (lockoutUntil == null) return false;
    return now.isBefore(lockoutUntil!);
  }

  int remainingLockoutSeconds(DateTime now) {
    if (lockoutUntil == null) return 0;
    final diff = lockoutUntil!.difference(now).inSeconds;
    return diff > 0 ? diff + 1 : 0;
  }
}