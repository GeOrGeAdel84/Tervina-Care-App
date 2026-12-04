import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/api_config.dart';
import '../session.dart';
import 'admin_sync.dart';
import 'api_client.dart';
import 'staff.dart';

/// What survives an app restart, in the OS keystore (Android Keystore / iOS Keychain).
///
/// Stored: the server-issued session token for staff and for customers, the biometric
/// switch, and, only if the user ticks "remember me", the sign-in form values.
/// Never stored: the authenticator code, and nothing in plain preferences.
///
/// The browser has no keystore. The web build keeps the same values in memory only, so a
/// page refresh signs the user out again. That is on purpose: a browser test build should
/// not leave a session behind on a shared machine.
const _store = FlutterSecureStorage();
final Map<String, String> _web = {};

Future<String?> _read(String key) async {
  if (kIsWeb) return _web[key];
  try {
    // A stuck keystore must never hold up start-up: give up after a few seconds.
    return await _store.read(key: key).timeout(const Duration(seconds: 5));
  } catch (_) {
    return null;
  }
}

Future<void> _write(String key, String value) async {
  if (kIsWeb) {
    _web[key] = value;
    return;
  }
  try {
    await _store.write(key: key, value: value).timeout(const Duration(seconds: 5));
  } catch (_) {}
}

Future<void> _delete(String key) async {
  if (kIsWeb) {
    _web.remove(key);
    return;
  }
  try {
    await _store.delete(key: key).timeout(const Duration(seconds: 5));
  } catch (_) {}
}

const _kStaff = 'staff_token';
const _kCustomer = 'customer_token';
const _kBiometric = 'biometric_lock';
const _kLoginId = 'saved_login_id';
const _kLoginPass = 'saved_login_pass';

/// True when the last start-up restored a session from the keystore, so the app can ask for
/// a fingerprint before showing it.
bool restoredFromStorage = false;

/// Set once at start-up: the app opens on the fingerprint gate instead of the home screen.
bool lockOnStart = false;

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

bool _expired(String token) {
  final exp = _expiry(token);
  return exp != null && exp <= DateTime.now().millisecondsSinceEpoch ~/ 1000;
}

// ------------------------------------------------------------------ staff session

Future<void> saveStaffSession(String token) async {
  if (!useRealApi) return;
  await _write(_kStaff, token);
}

// ------------------------------------------------------------------ customer session

Future<void> saveCustomerSession(String token) async {
  if (!useRealApi) return;
  await _write(_kCustomer, token);
}

// ------------------------------------------------------------------ shared

Future<void> clearSavedSession() async {
  await _delete(_kStaff);
  await _delete(_kCustomer);
  restoredFromStorage = false;
}

/// Call once at start-up (real mode only). Signs the user back in with the saved token,
/// staff first, then customer. Leaves `restoredFromStorage` true when a session came back.
Future<void> restoreSavedSessions() async {
  restoredFromStorage = false;
  if (!useRealApi) return;
  if (await _restoreStaff()) {
    restoredFromStorage = true;
    return;
  }
  if (await _restoreCustomer()) restoredFromStorage = true;
}

/// Kept for older call sites: staff only.
Future<void> restoreStaffSession() async {
  if (!useRealApi) return;
  if (await _restoreStaff()) restoredFromStorage = true;
}

Future<bool> _restoreStaff() async {
  final token = await _read(_kStaff);
  if (token == null || token.isEmpty) return false;
  if (_expired(token)) {
    await _delete(_kStaff);
    return false;
  }
  api.token = token;
  try {
    final u = staffFromJson(await api.get('/api/admin/me') as Map);
    session.loginStaff(u);
    await loadAdminOrders();
    if (u.can(Perm.users)) await loadStaffUsers();
    return true;
  } on ApiException catch (e) {
    api.token = null;
    if (e.status == 401 || e.status == 403) await _delete(_kStaff); // expired or disabled on the server
    return false;
  } catch (_) {
    api.token = null;
    return false;
  }
}

Future<bool> _restoreCustomer() async {
  final token = await _read(_kCustomer);
  if (token == null || token.isEmpty) return false;
  if (_expired(token)) {
    await _delete(_kCustomer);
    return false;
  }
  api.token = token;
  try {
    final me = await api.get('/api/me') as Map;
    session.loginPatient(phoneNumber: (me['phone'] ?? '') as String, fullName: (me['name'] ?? '') as String);
    session.mustChangePassword = me['must_change_password'] == true;
    return true;
  } on ApiException catch (e) {
    api.token = null;
    if (e.status == 401 || e.status == 403) await _delete(_kCustomer);
    return false;
  } catch (_) {
    api.token = null;
    return false;
  }
}

// ------------------------------------------------------------------ biometric switch

Future<bool> biometricLockEnabled() async => (await _read(_kBiometric)) == '1';

Future<void> setBiometricLock(bool on) async {
  if (on) {
    await _write(_kBiometric, '1');
  } else {
    await _delete(_kBiometric);
  }
}

// ------------------------------------------------------------------ remembered sign-in form

Future<({String id, String pass})?> readSavedLogin() async {
  final id = await _read(_kLoginId);
  final pass = await _read(_kLoginPass);
  if (id == null || id.isEmpty || pass == null) return null;
  return (id: id, pass: pass);
}

Future<void> saveLogin(String id, String pass) async {
  await _write(_kLoginId, id);
  await _write(_kLoginPass, pass);
}

Future<void> clearSavedLogin() async {
  await _delete(_kLoginId);
  await _delete(_kLoginPass);
}

/// Small non-secret app preferences (display choices). Same storage rules as above:
/// keystore on the phone, memory only on the web.
Future<String?> readPref(String key) => _read('pref_$key');
Future<void> writePref(String key, String value) => _write('pref_$key', value);
