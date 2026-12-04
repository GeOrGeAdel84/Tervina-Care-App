/// Browser build: there is no fingerprint reader to talk to, so the app behaves exactly as
/// it does without the feature and never shows the switch.
Future<bool> biometricAvailable() async => false;

Future<bool> askBiometric(String reason) async => false;
