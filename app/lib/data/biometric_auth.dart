/// Fingerprint / face unlock.
///
/// The plugin has no browser implementation and its Dart side pulls in dart:io, so the
/// web build compiles the stub below instead. Both files expose the same two functions.
export 'biometric_auth_stub.dart' if (dart.library.io) 'biometric_auth_device.dart';
