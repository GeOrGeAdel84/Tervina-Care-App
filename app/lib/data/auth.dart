import 'staff.dart';
import '../session.dart';
import 'api_client.dart';
import 'admin_sync.dart';
import 'saved_session.dart';

class StaffChallenge {
  final String id;
  StaffChallenge(this.id);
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

  /// Step 1 of staff sign-in: username + password. The OTP is step 2.
  Future<StaffChallenge> startStaffLogin(String username, String password) async {
    final r = await api.post('/api/admin/login', {'username': username, 'password': password});
    return StaffChallenge(r['challenge_id'] as String);
  }

  Future<void> verifyStaffOtp(StaffChallenge ch, String code) async {
    final r = await api.post('/api/admin/verify-otp', {'challenge_id': ch.id, 'code': code});
    api.token = r['token'] as String;
    await saveStaffSession(api.token!);
    final u = staffFromJson(r['staff'] as Map);
    session.loginStaff(u);
    await loadAdminOrders();
    if (u.can(Perm.users)) await loadStaffUsers();
  }
}

final ApiAuth apiAuth = ApiAuth();
