import '../config/api_config.dart';
import 'api_client.dart';
import 'saved_session.dart';

/// One forgotten-password request as the dashboard sees it.
class PasswordRequest {
  final int id;
  final int userId;
  final String type; // customer | staff
  final String name;
  final String phone;
  final String username;
  PasswordRequest({required this.id, required this.userId, required this.type, required this.name,
      required this.phone, required this.username});

  factory PasswordRequest.fromJson(Map j) => PasswordRequest(
        id: j['id'] as int,
        userId: j['user_id'] as int,
        type: (j['user_type'] ?? 'customer') as String,
        name: (j['name'] ?? '') as String,
        phone: (j['phone'] ?? '') as String,
        username: (j['username'] ?? '') as String,
      );

  String get contact => phone.isNotEmpty ? phone : (username.isEmpty ? '' : '@$username');
}

/// Forgotten passwords: the request from the app, the temporary password from the dashboard.
/// No SMS or WhatsApp is sent; the admin reads the temporary password to the person.
class ApiPasswordReset {
  Future<void> requestCustomerReset(String phone) async {
    if (!useRealApi) return; // demo: nothing is sent anywhere
    await api.post('/api/auth/forgot-password', {'phone': phone});
  }

  Future<List<PasswordRequest>> list() async {
    if (!useRealApi) return const [];
    final r = await api.get('/api/admin/password-requests') as List;
    return [for (final j in r) PasswordRequest.fromJson(j as Map)];
  }

  Future<String> tempForCustomer(int customerId) async {
    if (!useRealApi) return 'Tervina1234';
    final r = await api.post('/api/admin/customers/$customerId/temp-password');
    return (r as Map)['temp_password'] as String;
  }

  Future<String> tempForStaff(int staffId) async {
    if (!useRealApi) return 'Tervina1234';
    final r = await api.post('/api/admin/staff/$staffId/temp-password');
    return (r as Map)['temp_password'] as String;
  }

  Future<void> dismiss(int requestId) async {
    if (!useRealApi) return;
    await api.post('/api/admin/password-requests/$requestId/dismiss');
  }

  /// Customer sets a real password. A temporary one needs no current password.
  ///
  /// The server bumps the account's password version and every older token dies, so the new token it
  /// returns has to be stored here or the very next request signs the customer out.
  Future<void> setCustomerPassword(String newPassword, {String? currentPassword}) async {
    if (!useRealApi) return;
    final r = await api.post('/api/auth/password',
        {'new_password': newPassword, if (currentPassword != null) 'current_password': currentPassword});
    final token = (r as Map)['token'] as String?;
    if (token != null && token.isNotEmpty) await saveCustomerSession(token);
  }

  Future<void> setStaffPassword(String currentPassword, String newPassword) async {
    if (!useRealApi) return;
    final r = await api.post('/api/admin/me/password',
        {'current_password': currentPassword, 'new_password': newPassword});
    final token = (r as Map)['token'] as String?;
    if (token != null && token.isNotEmpty) await saveStaffSession(token);
  }
}

final ApiPasswordReset apiPasswordReset = ApiPasswordReset();
