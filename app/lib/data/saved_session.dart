import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/api_config.dart';
import '../session.dart';
import 'admin_sync.dart';
import 'api_client.dart';
import 'staff.dart';

/// Keeps a staff sign-in on the device (Android Keystore / iOS Keychain) so the admin does not
/// retype password + code on every launch. Only the server-issued session token is stored, never the
/// password or the authenticator code. The token expires on the server (STAFF_TOKEN_HOURS, 48 h).
const _store = FlutterSecureStorage();
const _key = 'staff_token';

/// The browser has no OS keystore, so the web build keeps the token in memory only: it survives
/// navigation inside the app but not a page refresh. Android and iOS keep the keystore path as is.
String? _webToken;

Future<String?> _readToken() async {
  if (kIsWeb) return _webToken;
  return _store.read(key: _key);
}

Future<void> _writeToken(String value) async {
  if (kIsWeb) {
    _webToken = value;
    return;
  }
  await _store.write(key: _key, value: value);
}

Future<void> _deleteToken() async {
  if (kIsWeb) {
    _webToken = null;
    return;
  }
  await _store.delete(key: _key);
}

/// Seconds since epoch of the token's `exp` claim, or null if it cannot be read.
int? _expiry(String token) {
  try {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1])))) as Map;
    return (payload['exp'] as num?)?.toInt();
  } catch (_) {
    return null;
  }
}

Future<void> saveStaffSession(String token) async {
  if (!useRealApi) return;
  try {
    await _writeToken(token);
  } catch (_) {}
}

Future<void> clearSavedSession() async {
  try {
    await _deleteToken();
  } catch (_) {}
}

/// Call once at start-up (real mode only). Signs the admin back in if the saved token is still valid.
Future<void> restoreStaffSession() async {
  if (!useRealApi) return;
  try {
    final token = await _readToken();
    if (token == null) return;
    final exp = _expiry(token);
    if (exp == null || exp <= DateTime.now().millisecondsSinceEpoch ~/ 1000) {
      await clearSavedSession();
      return;
    }
    api.token = token;
    final u = staffFromJson(await api.get('/api/admin/me') as Map);
    session.loginStaff(u);
    await loadAdminOrders();
    if (u.can(Perm.users)) await loadStaffUsers();
  } on ApiException catch (e) {
    api.token = null;
    if (e.status == 401 || e.status == 403) await clearSavedSession(); // expired or disabled on the server
  } catch (_) {
    api.token = null;
  }
}
