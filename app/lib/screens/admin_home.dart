import 'package:flutter/material.dart';
import '../data/admin_sync.dart';
import '../config/brand.dart';
import '../data/staff.dart';
import '../i18n.dart';
import '../session.dart';
import 'admin.dart';
import 'admin_customers.dart';
import 'admin_services.dart';
import 'admin_users.dart';
import 'avatar.dart';
import 'notifications.dart';

/// Home for staff: a big Order management card with live counters, then one tile per feature.
/// Everything is shown only when the user has the matching permission.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});
  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _Tile {
  final String id, title;
  final IconData icon;
  final Color color;
  final String? sub;
  final VoidCallback onTap;
  _Tile(this.id, this.title, this.icon, this.color, this.sub, this.onTap);
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  Future<void> _open(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    if (mounted) setState(() {}); // counters may have changed
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: session, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final ar = i18n.isAr;
    final live = mockOrders.where((o) => !o.cancelled).toList();
    int n(Stage s) => live.where((o) => o.stage == s).length;
    final tiles = <_Tile>[
      if (session.can(Perm.orders))
        _Tile('dashboard', ar ? 'لوحة التحكم' : 'Dashboard', Icons.insights_rounded, const Color(0xFF2D9CDB), null, () => _open(const AdminStatsScreen())),
      if (session.can(Perm.customers))
        _Tile('customers', ar ? 'إدارة العملاء' : 'Customers', Icons.groups_rounded, const Color(0xFF10B981),
            adminOrdersHasMore ? null : (ar ? '${mockOrders.map((o) => o.phone).toSet().length} عميل' : '${mockOrders.map((o) => o.phone).toSet().length} customers'),
            () => _open(const CustomersDashboardScreen())),
      if (session.can(Perm.services))
        _Tile('services', ar ? 'الخدمات والأسعار' : 'Services & prices', Icons.sell_rounded, const Color(0xFF8B5CF6), null, () => _open(const ServicePricesScreen())),
      if (session.can(Perm.users))
        _Tile('users', ar ? 'المستخدمين والصلاحيات' : 'Users & permissions', Icons.admin_panel_settings_rounded, const Color(0xFFEF4444),
            staffUsers.isEmpty ? null : (ar ? '${staffUsers.length} مستخدم' : '${staffUsers.length} users'), () => _open(const StaffUsersScreen())),
    ];

    Widget pill(int v, String l) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: .22), borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              Text('$v${adminOrdersHasMore ? '+' : ''}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, height: 1.1)),
              Text(l, style: const TextStyle(fontSize: 11, color: Colors.white70)),
            ]),
          ),
        );

    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
      Row(children: [
        const UserAvatar(role: Role.admin, radius: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ar ? 'أهلاً، ${session.name}' : 'Hello, ${session.name}',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Brand.heading(context))),
            Text(session.isSuper ? (ar ? 'مدير النظام' : 'Super admin') : (ar ? 'فريق التشغيل' : 'Operations team'),
                style: TextStyle(fontSize: 12.5, color: Brand.subtext(context))),
          ]),
        ),
        const NotificationBell(),
      ]),
      const SizedBox(height: 16),
      if (session.can(Perm.orders))
        InkWell(
          key: const ValueKey('shortcut_orders'),
          borderRadius: BorderRadius.circular(24),
          onTap: () => shellTab.value = 1,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Brand.primary, Brand.medicalBlue]),
            ),
            child: Column(children: [
              Row(children: [
                Container(
                  width: 60, height: 60,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .22), borderRadius: BorderRadius.circular(18)),
                  child: const Icon(Icons.assignment_turned_in_rounded, size: 36, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(ar ? 'إدارة الطلبات' : 'Order management', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white)),
                    Text(ar ? 'اضغط لمتابعة الطلبات' : 'Tap to follow orders', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ]),
                ),
                const Icon(Icons.chevron_left, color: Colors.white),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                pill(n(Stage.fresh), ar ? 'جديد' : 'New'),
                pill(n(Stage.confirmed), ar ? 'مؤكد' : 'Confirmed'),
                pill(n(Stage.onWay), ar ? 'في الطريق' : 'On the way'),
                pill(n(Stage.done), ar ? 'تم' : 'Done'),
              ]),
            ]),
          ),
        ),
      if (tiles.isEmpty && !session.can(Perm.orders))
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(ar ? 'مفيش صلاحيات متفعّلة لحسابك. كلّم مدير النظام.' : 'No permissions are enabled for your account. Ask the super admin.',
              textAlign: TextAlign.center),
        ),
      const SizedBox(height: 14),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.35,
        children: [
          for (final t in tiles)
            InkWell(
              key: ValueKey('shortcut_${t.id}'),
              borderRadius: BorderRadius.circular(20),
              onTap: t.onTap,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: t.color.withValues(alpha: .16),
                  border: Border.all(color: t.color.withValues(alpha: .45)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(t.icon, size: 40, color: t.color),
                  const Spacer(),
                  Text(t.title, maxLines: 2, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                  if (t.sub != null) Text(t.sub!, style: TextStyle(fontSize: 11.5, color: Brand.subtext(context))),
                ]),
              ),
            ),
        ],
      ),
    ]);
  }
}
