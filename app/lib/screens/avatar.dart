import 'package:flutter/material.dart';
import '../session.dart';

/// Guest, customer and admin each get their own picture. Admin follows the staff member's gender.
class UserAvatar extends StatelessWidget {
  final Role role;
  final double radius;
  const UserAvatar({super.key, required this.role, this.radius = 30});

  @override
  Widget build(BuildContext context) {
    final asset = switch (role) {
      Role.patient => 'assets/images/avatar_customer.jpg',
      Role.admin => session.staffFemale ? 'assets/images/avatar_admin.jpg' : 'assets/images/avatar_admin_m.jpg',
      Role.guest => 'assets/images/avatar_guest.jpg',
    };
    return CircleAvatar(radius: radius, backgroundImage: AssetImage(asset));
  }
}
