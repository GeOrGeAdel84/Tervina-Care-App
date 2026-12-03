import 'package:flutter/material.dart';
import 'config/api_config.dart';
import 'data/admin_sync.dart';
import 'data/api_client.dart';
import 'data/saved_session.dart';
import 'data/staff.dart';

enum Role { guest, patient, admin }

/// Mock session. Nothing is stored or sent anywhere: it lives in memory only
/// and is replaced by real auth in Phase 2.
class Session extends ChangeNotifier {
  Role role = Role.guest;
  String name = '';
  String phone = '';
  StaffUser? staff;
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
    notifyListeners();
  }

  void loginStaff(StaffUser u) {
    role = Role.admin;
    staff = u;
    name = u.name;
    phone = '';
    notifyListeners();
  }

  void refresh() => notifyListeners();

  void logout() {
    if (useRealApi) {
      api.token = null;
      clearSavedSession();
      clearAdminData();
    }
    role = Role.guest;
    staff = null;
    name = '';
    phone = '';
    notifyListeners();
  }
}

final session = Session();

/// Selected bottom tab of the main shell (0 = Home). Set to 0 after a customer signs in.
final ValueNotifier<int> shellTab = ValueNotifier<int>(0);
