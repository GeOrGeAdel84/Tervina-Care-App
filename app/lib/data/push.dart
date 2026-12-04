import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../session.dart';
import 'api_client.dart';

/// Android system notifications through Firebase Cloud Messaging.
///
/// Off unless the build passes PUSH_ENABLED=true plus the four Firebase values
/// (they come from the Firebase console when the Android app is registered).
/// Nothing is hard-coded here, so the app builds and runs exactly as before
/// until those values are supplied:
///
///   --dart-define=PUSH_ENABLED=true
///   --dart-define=FIREBASE_API_KEY=...
///   --dart-define=FIREBASE_APP_ID=...
///   --dart-define=FIREBASE_SENDER_ID=...
///   --dart-define=FIREBASE_PROJECT_ID=...
const bool pushEnabled = bool.fromEnvironment('PUSH_ENABLED', defaultValue: false);
const String _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const String _appId = String.fromEnvironment('FIREBASE_APP_ID');
const String _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
const String _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

bool get pushConfigured =>
    !kIsWeb && pushEnabled && _apiKey.isNotEmpty && _appId.isNotEmpty && _senderId.isNotEmpty && _projectId.isNotEmpty;

bool _ready = false;
String? _token;

Future<void> initPush() async {
  if (!pushConfigured) return;
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        messagingSenderId: _senderId,
        projectId: _projectId,
      ),
    );
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    _token = await messaging.getToken();
    messaging.onTokenRefresh.listen((t) {
      _token = t;
      registerPushToken();
    });
    // Tapping the notification opens the app; the bell refreshes on its own.
    FirebaseMessaging.onMessageOpenedApp.listen((_) {});
    _ready = true;
  } catch (e) {
    debugPrint('push is off: $e');
  }
}

/// Called after a successful sign-in (and when the token is refreshed).
Future<void> registerPushToken() async {
  if (!pushConfigured || !useRealApi || api.token == null) return;
  try {
    if (!_ready) await initPush();
    final t = _token ?? await FirebaseMessaging.instance.getToken();
    if (t == null) return;
    _token = t;
    await api.post(session.isAdmin ? '/api/admin/push/register' : '/api/push/register', {'token': t});
  } catch (e) {
    debugPrint('push register failed: $e');
  }
}

/// Called on sign-out so the phone stops receiving the previous account's messages.
Future<void> unregisterPushToken() async {
  if (!pushConfigured || !useRealApi || _token == null) return;
  try {
    await api.post(session.isAdmin ? '/api/admin/push/unregister' : '/api/push/unregister', {'token': _token});
  } catch (_) {
    // nothing to do: a dead token is removed on the server when Google rejects it
  }
}
