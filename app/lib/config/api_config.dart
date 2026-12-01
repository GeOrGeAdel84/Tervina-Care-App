/// Backend switch. The default is the mock (demo) build, so the web demo keeps working.
///
/// Real backend:
///   flutter run --dart-define=API_MODE=real --dart-define=API_BASE_URL=http://localhost:8000
/// Android emulator reaches your PC at http://10.0.2.2:8000, a real phone needs your PC's LAN IP.
const String apiMode = String.fromEnvironment('API_MODE', defaultValue: 'mock'); // mock | real
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000');
const bool useRealApi = apiMode == 'real';
