import 'package:flutter/material.dart';
import 'config/api_config.dart';
import 'data/admin_sync.dart';
import 'data/api_client.dart';
import 'data/saved_session.dart';
import 'data/staff.dart';
import 'data/push.dart';

enum Role { guest, patient, admin }

/// Mock session. Nothing is stored or sent anywhere: it lives in memory only
/// and is replaced by real auth in Phase 2.
class Session extends ChangeNotifier {
  Role role = Role.guest;
  String name = '';
  String phone = '';
  StaffUser? staff;
  /// True when the password was set by an admin and must be replaced before using the app.
  bool mustChangePassword = false;
  bool get staffFemale => staff?.female ?? false;
  bool get isSuper => staff?.isSuper ?? false;
  bool can(Perm p) => staff?.can(p) ?? false;

  bool get isGuest => role == Role.guest;
  bool get isAdmin => role == Role.admin;

  void loginPatient({String? phoneNumber, String? fullName}) {
    role = Role.patient;
    if (phoneNumber != null && phoneNumber.isNotEmpty) phone = phoneNumber;
    if (fullName != null && fullName.isNotEmpty) name = fullName;
    if (name.isEmpty) name = 'محمد أحمد';
    registerPushToken(); // Android push: the phone starts receiving this account's notifications
    notifyListeners();
  }

  void loginStaff(StaffUser u) {
    role = Role.admin;
    staff = u;
    name = u.name;
    phone = '';
    mustChangePassword = u.mustChangePassword;
    registerPushToken();
    notifyListeners();
  }

  void refresh() => notifyListeners();

  void logout() {
    if (useRealApi) {
      unregisterPushToken();
      api.token = null;
      clearSavedSession();
      clearAdminData();
    }
    role = Role.guest;
    staff = null;
    mustChangePassword = false;
    name = '';
    phone = '';
    notifyListeners();
  }
}

final session = Session();

/// Selected bottom tab of the main shell (0 = Home). Set to 0 after a customer signs in.
final ValueNotifier<int> shellTab = ValueNotifier<int>(0);
