import 'home_button.dart';
import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../config/api_config.dart';
import '../data/admin_sync.dart';
import '../data/staff.dart';
import '../data/password_reset.dart';
import 'password_reset.dart';
import 'otp_setup.dart';
import '../i18n.dart';
import '../session.dart';

Widget _roleChip(BuildContext context, StaffUser u, bool ar) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final c = dark ? (u.isSuper ? const Color(0xFFBFD7FF) : const Color(0xFF8CC4FF)) : (u.isSuper ? Brand.navy : Brand.medicalBlue);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(color: c.withValues(alpha: dark ? .22 : .15), borderRadius: BorderRadius.circular(20)),
    child: Text(u.isSuper ? (ar ? 'مدير النظام' : 'Super admin') : (ar ? 'موظف' : 'Staff'),
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: c)),
  );
}

class StaffUsersScreen extends StatefulWidget {
  const StaffUsersScreen({super.key});
  @override
  State<StaffUsersScreen> createState() => _StaffUsersScreenState();
}

class _StaffUsersScreenState extends State<StaffUsersScreen> {
  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(ar ? 'المستخدمين والصلاحيات' : 'Users and permissions')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const StaffEditScreen()));
          setState(() {});
        },
        icon: const Icon(Icons.person_add),
        label: Text(ar ? 'مستخدم جديد' : 'New user'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
        for (final u in staffUsers)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: InkWell(
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => StaffEditScreen(user: u)));
                setState(() {});
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundImage: AssetImage(u.female ? 'assets/images/avatar_admin.jpg' : 'assets/images/avatar_admin_m.jpg'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(u.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        const SizedBox(width: 8),
                        _roleChip(context, u, ar),
                      ]),
                      const SizedBox(height: 4),
                      Text('@${u.username}', textDirection: TextDirection.ltr, style: TextStyle(color: Brand.subtext(context), fontSize: 12.5)),
                      const SizedBox(height: 6),
                      Text(
                        u.isSuper
                            ? (ar ? 'كل الصلاحيات' : 'All permissions')
                            : u.perms.isEmpty ? (ar ? 'مشاهدة فقط' : 'View only') : u.perms.map((p) => permLabel(p, ar)).join(ar ? '، ' : ', '),
                        style: TextStyle(color: Brand.subtext(context), fontSize: 12.5, height: 1.5),
                      ),
                    ]),
                  ),
                  if (!u.active) Icon(Icons.block, color: Brand.heartRed, size: 20),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

class StaffEditScreen extends StatefulWidget {
  final StaffUser? user;
  const StaffEditScreen({super.key, this.user});
  @override
  State<StaffEditScreen> createState() => _StaffEditScreenState();
}

class _StaffEditScreenState extends State<StaffEditScreen> {
  late final name = TextEditingController(text: widget.user?.name ?? '');
  late final username = TextEditingController(text: widget.user?.username ?? '');
  final pass = TextEditingController();
  late bool female = widget.user?.female ?? false;
  late bool isSuper = widget.user?.isSuper ?? false;
  late bool active = widget.user?.active ?? true;
  late Set<Perm> perms = {...?widget.user?.perms};

  bool get isNew => widget.user == null;
  bool get isSelf => widget.user != null && session.staff != null && widget.user!.username == session.staff!.username;

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(isNew ? (ar ? 'مستخدم جديد' : 'New user') : (ar ? 'تعديل مستخدم' : 'Edit user'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: name, decoration: InputDecoration(labelText: ar ? 'الاسم' : 'Name', prefixIcon: const Icon(Icons.badge))),
        const SizedBox(height: 12),
        TextField(
            controller: username,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(labelText: ar ? 'اسم المستخدم' : 'Username', prefixIcon: const Icon(Icons.alternate_email))),
        const SizedBox(height: 12),
        TextField(
            controller: pass,
            keyboardType: TextInputType.visiblePassword,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
                labelText: isNew ? (ar ? 'كلمة المرور' : 'Password') : (ar ? 'كلمة مرور جديدة (اتركها فاضية لو مفيش تغيير)' : 'New password (leave empty to keep)'),
                prefixIcon: const Icon(Icons.lock))),
        const SizedBox(height: 16),
        Text(ar ? 'الصورة' : 'Picture', style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: false, label: Text(ar ? 'موظف' : 'Male')),
            ButtonSegment(value: true, label: Text(ar ? 'موظفة' : 'Female')),
          ],
          selected: {female},
          onSelectionChanged: (v) => setState(() => female = v.first),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(children: [
            SwitchListTile(
              value: isSuper,
              onChanged: (isSelf || useRealApi) ? null : (v) => setState(() => isSuper = v),
              title: Text(ar ? 'مدير النظام' : 'Super admin', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(ar ? 'كل الصلاحيات، وإدارة المستخدمين' : 'All permissions and user management'),
            ),
            if (!isSuper) ...[
              const Divider(height: 1),
              for (final p in Perm.values.where((p) => p != Perm.users || session.isSuper))
                SwitchListTile(
                  value: perms.contains(p),
                  onChanged: (v) => setState(() => v ? perms.add(p) : perms.remove(p)),
                  title: Text(permLabel(p, ar)),
                ),
            ],
            const Divider(height: 1),
            SwitchListTile(
              value: active,
              onChanged: isSelf ? null : (v) => setState(() => active = v),
              title: Text(ar ? 'الحساب مفعّل' : 'Account active'),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: name.text.trim().isEmpty && isNew
              ? null
              : () async {
                  final uname = username.text.trim();
                  if (uname.isEmpty || (isNew && pass.text.isEmpty)) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'اكتب اسم المستخدم وكلمة المرور' : 'Enter a username and password')));
                    return;
                  }
                  final clash = staffUsers.any((x) => x != widget.user && x.username.toLowerCase() == uname.toLowerCase());
                  if (clash) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'اسم المستخدم موجود بالفعل' : 'Username already exists')));
                    return;
                  }
                  if (useRealApi) {
                    String? otpUri;
                    try {
                      otpUri = await apiSaveStaff(widget.user,
                          username: uname, name: name.text.trim(), password: pass.text, female: female, active: active, perms: perms);
                    } catch (e) {
                      if (context.mounted) showApiError(context, e);
                      return;
                    }
                    session.refresh();
                    if (context.mounted) {
                      final nav = Navigator.of(context);
                      nav.pop(context);
                      if (otpUri != null && otpUri.isNotEmpty) {
                        nav.push(MaterialPageRoute(builder: (_) => OtpSetupScreen(uri: otpUri!, username: uname)));
                      }
                    }
                    return;
                  }
                  final u = widget.user ?? StaffUser(name: '', username: '');
                  u
                    ..name = name.text.trim()
                    ..username = uname
                    ..female = female
                    ..isSuper = isSuper
                    ..active = active
                    ..perms = perms;
                  if (pass.text.isNotEmpty) u.password = pass.text;
                  if (isNew) staffUsers.add(u);
                  session.refresh();
                  Navigator.pop(context);
                },
          child: Text(ar ? 'حفظ' : 'Save'),
        ),
        if (!isNew && useRealApi && session.can(Perm.users) && widget.user!.id != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('resetOtpButton'),
            onPressed: () async {
              try {
                final uri = await apiResetStaffOtp(widget.user!.id!);
                if (!context.mounted) return;
                if (uri.isEmpty) {
                  showApiError(context, 'OTP reset returned nothing');
                  return;
                }
                Navigator.push(context, MaterialPageRoute(
                    builder: (_) => OtpSetupScreen(uri: uri, username: widget.user!.username)));
              } catch (e) {
                if (context.mounted) showApiError(context, e);
              }
            },
            icon: const Icon(Icons.qr_code_2, size: 18),
            label: Text(ar ? 'إعادة تعيين OTP (QR)' : 'Reset OTP (QR)'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('tempPasswordButton'),
            onPressed: () async {
              try {
                final pw = await apiPasswordReset.tempForStaff(widget.user!.id!);
                if (context.mounted) await showTempPasswordDialog(context, pw, widget.user!.name);
              } catch (e) {
                if (context.mounted) showApiError(context, e);
              }
            },
            icon: const Icon(Icons.key, size: 18),
            label: Text(ar ? 'كلمة مرور مؤقتة' : 'Temporary password'),
          ),
        ],
        if (!isNew && !isSelf) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  content: Text(ar ? 'حذف المستخدم ${widget.user!.name}؟' : 'Delete user ${widget.user!.name}?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: Text(ar ? 'إلغاء' : 'Cancel')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: Text(ar ? 'حذف' : 'Delete')),
                  ],
                ),
              );
              if (ok == true) {
                if (useRealApi) {
                  try {
                    await apiDeleteStaff(widget.user!);
                  } catch (e) {
                    if (context.mounted) showApiError(context, e);
                    return;
                  }
                } else {
                  staffUsers.remove(widget.user);
                }
                if (context.mounted) Navigator.pop(context);
              }
            },
            icon: const Icon(Icons.delete_outline),
            style: TextButton.styleFrom(foregroundColor: Brand.heartRed),
            label: Text(ar ? 'حذف المستخدم' : 'Delete user'),
          ),
        ],
        const SizedBox(height: 8),
        if (!useRealApi) Text(ar ? 'نسخة معاينة: الحفظ في الذاكرة فقط.' : 'Design preview: changes live in memory only.',
            textAlign: TextAlign.center, style: TextStyle(color: Brand.subtext(context), fontSize: 12)),
      ]),
    );
  }
}
