import 'package:flutter/material.dart';

enum Role { guest, patient, admin }

/// Mock session. Nothing is stored or sent anywhere: it lives in memory only
/// and is replaced by real auth in Phase 2.
class Session extends ChangeNotifier {
  Role role = Role.guest;
  String name = '';
  String phone = '';

  bool get isGuest => role == Role.guest;
  bool get isAdmin => role == Role.admin;

  void loginPatient({String? phoneNumber, String? fullName}) {
    role = Role.patient;
    if (phoneNumber != null && phoneNumber.isNotEmpty) phone = phoneNumber;
    if (fullName != null && fullName.isNotEmpty) name = fullName;
    if (name.isEmpty) name = 'محمد أحمد';
    notifyListeners();
  }

  void loginAdmin(String username) {
    role = Role.admin;
    name = username;
    phone = '';
    notifyListeners();
  }

  void logout() {
    role = Role.guest;
    name = '';
    phone = '';
    notifyListeners();
  }
}

final session = Session();
