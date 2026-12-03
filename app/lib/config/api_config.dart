import 'package:flutter/foundation.dart' show kDebugMode;

/// Backend switch. The default is the mock (demo) build, so the web demo keeps working.
///
/// Real backend:
///   flutter run --dart-define=API_MODE=real        (uses the live server below)
///   flutter run --dart-define=API_MODE=real --dart-define=API_BASE_URL=http://localhost:8000   (local backend)
/// Android emulator reaches your PC at http://10.0.2.2:8000, a real phone needs your PC's LAN IP.
const String apiMode = String.fromEnvironment('API_MODE', defaultValue: 'mock'); // mock | real
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://prod.esmartsoft.net');
const bool useRealApi = apiMode == 'real';

/// Local development convenience only: prefill the sign-in screen so you do not retype
/// credentials on every run. Empty by default and ignored in release builds (kDebugMode).
/// Pass them only in your own terminal, never commit them:
///   --dart-define=DEV_USER=... --dart-define=DEV_PASS=... --dart-define=DEV_OTP=...
const String devUser = String.fromEnvironment('DEV_USER');
const String devPass = String.fromEnvironment('DEV_PASS');
const String devOtp = String.fromEnvironment('DEV_OTP');

String devPrefill(String v) => kDebugMode && useRealApi ? v : '';
