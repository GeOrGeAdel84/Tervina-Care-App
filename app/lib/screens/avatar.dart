import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../session.dart';

/// Guest gets a neutral icon, customer and admin each get their own picture.
class UserAvatar extends StatelessWidget {
  final Role role;
  final double radius;
  const UserAvatar({super.key, required this.role, this.radius = 30});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final asset = switch (role) {
      Role.patient => 'assets/images/avatar_customer.jpg',
      Role.admin => 'assets/images/avatar_admin.jpg',
      Role.guest => null,
    };
    if (asset == null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: Brand.primary.withValues(alpha: dark ? .3 : .12),
        child: Icon(Icons.person, size: radius * 1.05, color: dark ? Brand.medicalBlue : Brand.primary),
      );
    }
    return CircleAvatar(radius: radius, backgroundImage: AssetImage(asset));
  }
}
