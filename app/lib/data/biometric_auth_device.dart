/// Phone build: fingerprint or face, with the device PIN/pattern/passcode as the fallback,
/// which is what local_auth does when biometricOnly is false.
import 'package:local_auth/local_auth.dart';

final _auth = LocalAuthentication();

/// True when the phone can check a fingerprint/face or fall back to the device credential.
Future<bool> biometricAvailable() async {
  try {
    if (await _auth.isDeviceSupported()) return true;
    return await _auth.canCheckBiometrics;
  } catch (_) {
    return false;
  }
}

/// Asks for the fingerprint (or the device passcode). False means it did not go through,
/// including the case where the user cancelled or no biometrics are enrolled.
Future<bool> askBiometric(String reason) async {
  try {
    return await _auth.authenticate(
      localizedReason: reason,
      biometricOnly: false,
      persistAcrossBackgrounding: true,
    );
  } catch (_) {
    return false;
  }
}
