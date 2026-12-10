import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class BiometricSecurityService {
  final LocalAuthentication _auth;

  BiometricSecurityService({LocalAuthentication? auth})
      : _auth = auth ?? LocalAuthentication();

  Future<bool> canAuthenticate() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      return canCheck || isSupported;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate({required String localizedReason}) async {
    try {
      final isSupported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics || isSupported;
      if (!canCheck) return false;

      return await _auth.authenticate(
        localizedReason: localizedReason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false, // Mengizinkan fallback kredensial perangkat
          useErrorDialogs: true,
        ),
      );
    } on PlatformException catch (e) {
      print('Biometric error: ${e.message}');
      return false;
    } catch (_) {
      return false;
    }
  }
}
