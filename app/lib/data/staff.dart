/// Mock staff directory for the admin side (Phase-2 design only).
/// Replaced by a real backend with hashed passwords and server-side checks later.
enum Perm { orders, changeStatus, cancel, returns, delete, customers, services, users }

String permLabel(Perm p, bool ar) => switch (p) {
      Perm.orders => ar ? 'إدارة الطلبات (عرض ومتابعة)' : 'Order management (view)',
      Perm.users => ar ? 'إدارة المستخدمين والصلاحيات' : 'Users and permissions',
      Perm.changeStatus => ar ? 'تغيير حالة الطلب' : 'Change order status',
      Perm.cancel => ar ? 'إلغاء الطلبات' : 'Cancel orders',
      Perm.returns => ar ? 'المرتجع' : 'Returns',
      Perm.delete => ar ? 'حذف الطلبات' : 'Delete orders',
      Perm.customers => ar ? 'إدارة العملاء' : 'Customer management',
      Perm.services => ar ? 'إدارة الخدمات والأسعار' : 'Services and prices',
    };

class StaffUser {
  int? id; // backend id (null for the offline demo users)
  String name, username, password;
  bool female, isSuper, active;
  bool mustChangePassword;
  Set<Perm> perms;
  StaffUser({
    this.id,
    required this.name,
    required this.username,
    this.password = '123456',
    this.female = false,
    this.isSuper = false,
    this.active = true,
    this.mustChangePassword = false,
    Set<Perm>? perms,
  }) : perms = perms ?? {};

  bool can(Perm p) => isSuper || perms.contains(p);
}

/// Demo accounts. Code for the verification step is [demoOtp].
const String demoOtp = '1234';

final List<StaffUser> staffUsers = [
  StaffUser(name: 'مدير النظام', username: 'admin', isSuper: true),
  StaffUser(name: 'منى', username: 'mona', female: true, perms: {Perm.orders, Perm.changeStatus, Perm.cancel, Perm.returns, Perm.customers, Perm.services}),
  StaffUser(name: 'أحمد', username: 'ahmed', perms: {Perm.orders, Perm.changeStatus}),
];

StaffUser? findStaff(String username, String password) {
  for (final u in staffUsers) {
    if (u.username.toLowerCase() == username.trim().toLowerCase() && u.password == password) return u;
  }
  return null;
}

/// Keys used by the backend API.
String permKey(Perm p) => switch (p) {
      Perm.orders => 'orders',
      Perm.users => 'users',
      Perm.changeStatus => 'change_status',
      Perm.cancel => 'cancel',
      Perm.returns => 'returns',
      Perm.delete => 'delete',
      Perm.customers => 'customers',
      Perm.services => 'services',
    };

Perm? permFromKey(String k) {
  for (final p in Perm.values) {
    if (permKey(p) == k) return p;
  }
  return null;
}
