import 'staff.dart';
import '../session.dart';
import 'api_client.dart';
import 'admin_sync.dart';
import 'saved_session.dart';

class StaffChallenge {
  final String id;

  /// True when the server signed the admin in with the password alone (ADMIN_OTP_REQUIRED is off
  /// during the testing period), so the app has no authenticator code to ask for.
  final bool signedIn;
  StaffChallenge(this.id, {this.signedIn = false});
}

/// Real sign-in against the backend (only used when API_MODE=real).
class ApiAuth {
  Future<void> registerCustomer({required String name, required String phone, required String password}) async {
    final r = await api.post('/api/auth/register', {'name': name, 'phone': phone, 'password': password});
    _customer(r);
  }

  /// Returns true when the customer must set a new password before using the app
  /// (an admin gave them a temporary one).
  Future<bool> loginCustomer({required String phone, required String password}) async {
    final r = await api.post('/api/auth/login', {'phone': phone, 'password': password});
    _customer(r);
    return (r['customer'] as Map)['must_change_password'] == true;
  }

  void _customer(dynamic r) {
    api.token = r['token'] as String;
    final c = r['customer'] as Map;
    session.loginPatient(phoneNumber: c['phone'] as String, fullName: c['name'] as String);
    saveCustomerSession(api.token!); // stay signed in on this phone until the token expires
  }

  /// Step 1 of staff sign-in: username + password. Normally the OTP is step 2; while the
  /// admin authenticator step is switched off the server returns the session token here instead.
  Future<StaffChallenge> startStaffLogin(String username, String password) async {
    final r = await api.post('/api/admin/login', {'username': username, 'password': password});
    final token = r['token'] as String?;
    if (token != null && token.isNotEmpty) {
      await _staffSignedIn(r);
      return StaffChallenge('', signedIn: true);
    }
    return StaffChallenge(r['challenge_id'] as String);
  }

  Future<void> verifyStaffOtp(StaffChallenge ch, String code) async {
    final r = await api.post('/api/admin/verify-otp', {'challenge_id': ch.id, 'code': code});
    await _staffSignedIn(r);
  }

  Future<void> _staffSignedIn(dynamic r) async {
    api.token = r['token'] as String;
    await saveStaffSession(api.token!);
    final u = staffFromJson(r['staff'] as Map);
    session.loginStaff(u);
    await loadAdminOrders();
    if (u.can(Perm.users)) await loadStaffUsers();
  }
}

final ApiAuth apiAuth = ApiAuth();
