import 'package:flutter/material.dart';

import '../config/brand.dart';
import '../data/staff.dart';
import '../i18n.dart';
import '../session.dart';
import 'admin.dart';
import 'admin_customers.dart';
import 'admin_services.dart';
import 'admin_users.dart';
import 'avatar.dart';

/// Home for staff: one shortcut per feature, shown only when the user has its permission.
class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    void open(Widget w) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final items = <_Shortcut>[
          if (session.can(Perm.orders))
            _Shortcut(
              'dashboard',
              Icons.dashboard_customize,
              ar ? 'لوحة التحكم' : 'Dashboard',
              ar ? 'الأرقام والرسوم' : 'Figures and charts',
              () => open(const AdminStatsScreen()),
            ),
          if (session.can(Perm.orders))
            _Shortcut(
              'orders',
              Icons.list_alt,
              ar ? 'إدارة الطلبات' : 'Order management',
              ar ? 'متابعة الطلبات وحالتها' : 'Follow and update orders',
              () => shellTab.value = 1,
            ),
          if (session.can(Perm.customers))
            _Shortcut(
              'customers',
              Icons.groups,
              ar ? 'إدارة العملاء' : 'Customer management',
              ar ? 'العملاء وطلباتهم' : 'Customers and their orders',
              () => open(const CustomersDashboardScreen()),
            ),
          if (session.can(Perm.services))
            _Shortcut(
              'services',
              Icons.sell,
              ar ? 'الخدمات والأسعار' : 'Services and prices',
              ar ? 'السعر الافتراضي لكل خدمة' : 'Default price per service',
              () => open(const ServicePricesScreen()),
            ),
          if (session.can(Perm.users))
            _Shortcut(
              'users',
              Icons.manage_accounts,
              ar ? 'المستخدمين والصلاحيات' : 'Users and permissions',
              ar ? 'الموظفين وصلاحياتهم' : 'Staff and what they can do',
              () => open(const StaffUsersScreen()),
            ),
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Row(
              children: [
                const UserAvatar(role: Role.admin, radius: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.name,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Brand.heading(context),
                        ),
                      ),
                      Text(
                        session.isSuper
                            ? (ar ? 'مدير النظام' : 'Super admin')
                            : (ar ? 'فريق التشغيل' : 'Operations team'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Brand.subtext(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  ar ? 'مفيش صلاحيات متفعّلة لحسابك. كلّم مدير النظام.' : 'No permissions are enabled for your account. Ask the super admin.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final s in items)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  key: ValueKey('shortcut_${s.id}'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Brand.accent(context).withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(s.icon, color: Brand.accent(context)),
                  ),
                  title: Text(
                    s.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: Text(
                    s.sub,
                    style: TextStyle(
                      color: Brand.subtext(context),
                      fontSize: 12.5,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: s.onTap,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Shortcut {
  final String id;
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  _Shortcut(this.id, this.icon, this.title, this.sub, this.onTap);
}
