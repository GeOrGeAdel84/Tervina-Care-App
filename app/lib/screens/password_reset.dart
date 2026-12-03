import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/brand.dart';
import '../data/api_client.dart';
import '../data/password_reset.dart';
import '../data/staff.dart';
import '../i18n.dart';
import '../session.dart';
import 'home_button.dart';

/// "Forgot password" for a customer: asks for the phone and sends the request to the
/// dashboard. No SMS or WhatsApp is sent, so the message tells them the office will call.
Future<void> showForgotPasswordSheet(BuildContext context) async {
  final ar = i18n.isAr;
  final phone = TextEditingController(text: session.phone);
  final sent = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(ar ? 'نسيت كلمة المرور' : 'Forgot password'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(ar
            ? 'اكتب رقم الموبايل اللي سجلت بيه. الطلب بيوصل للإدارة، وبنكلمك ونبعتلك كلمة مرور مؤقتة تغيّرها أول ما تدخل.'
            : 'Enter the mobile number you signed up with. The request goes to the office, we call you with a temporary password, and you change it on the first sign-in.'),
        const SizedBox(height: 14),
        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: ar ? 'رقم الموبايل' : 'Mobile number', prefixIcon: const Icon(Icons.phone)),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(ar ? 'إلغاء' : 'Cancel')),
        ElevatedButton(
          onPressed: () async {
            final p = phone.text.trim();
            if (p.isEmpty) return;
            try {
              await apiPasswordReset.requestCustomerReset(p);
              if (c.mounted) Navigator.pop(c, true);
            } on ApiException catch (e) {
              if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(e.message)));
            }
          },
          child: Text(ar ? 'ابعت الطلب' : 'Send request'),
        ),
      ],
    ),
  );
  if (sent == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(i18n.isAr
          ? 'طلبك وصل للإدارة. هنتواصل معاك ونبعتلك كلمة مرور مؤقتة.'
          : 'Your request reached the office. We will call you with a temporary password.'),
      duration: const Duration(seconds: 4),
    ));
  }
}

/// Shown once to the admin: the temporary password, with a copy button.
Future<void> showTempPasswordDialog(BuildContext context, String password, String who) async {
  final ar = i18n.isAr;
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(ar ? 'كلمة مرور مؤقتة' : 'Temporary password'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(ar ? 'لـ $who. دي هتظهر مرة واحدة بس.' : 'For $who. Shown once only.'),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          decoration: BoxDecoration(color: Brand.softBlue, borderRadius: BorderRadius.circular(10)),
          child: SelectableText(password,
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
        ),
        const SizedBox(height: 10),
        Text(ar
            ? 'قولها له بالتليفون، وهو لازم يغيّرها أول ما يدخل.'
            : 'Read it to them by phone; they must change it on the first sign-in.'),
      ]),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: password));
            ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(ar ? 'اتنقلت' : 'Copied')));
          },
          child: Text(ar ? 'نسخ' : 'Copy'),
        ),
        ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(ar ? 'تم' : 'Done')),
      ],
    ),
  );
}

/// The forced screen after a temporary password: pick a real one before going on.
class SetPasswordScreen extends StatefulWidget {
  final bool staff;
  final String currentPassword;
  const SetPasswordScreen({super.key, required this.staff, this.currentPassword = ''});
  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final pass = TextEditingController();
  final again = TextEditingController();
  bool hide = true;
  String? error;

  int get minLen => widget.staff ? 8 : 4;

  Future<void> _save() async {
    final ar = i18n.isAr;
    if (pass.text.length < minLen) {
      setState(() => error = ar ? 'كلمة المرور قصيرة، $minLen حروف على الأقل' : 'Too short, at least $minLen characters');
      return;
    }
    if (pass.text != again.text) {
      setState(() => error = ar ? 'الكلمتين مش متطابقتين' : 'The two passwords do not match');
      return;
    }
    try {
      if (widget.staff) {
        await apiPasswordReset.setStaffPassword(widget.currentPassword, pass.text);
      } else {
        await apiPasswordReset.setCustomerPassword(pass.text);
      }
      session.mustChangePassword = false;
      session.staff?.mustChangePassword = false;
      session.refresh();
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(ar ? 'كلمة مرور جديدة' : 'New password')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(ar ? 'لازم تغيّر كلمة المرور الأول' : 'Set a new password first',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Brand.heading(context))),
          const SizedBox(height: 6),
          Text(
              ar
                  ? 'اللي معاك دلوقتي كلمة مرور مؤقتة من الإدارة. اختار واحدة جديدة خاصة بيك، ومتقولهاش لحد.'
                  : 'The password you used is temporary. Choose your own new one and keep it private.',
              style: TextStyle(color: Brand.subtext(context), height: 1.5)),
          const SizedBox(height: 20),
          TextField(
            controller: pass,
            obscureText: hide,
            keyboardType: TextInputType.visiblePassword,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: ar ? 'كلمة المرور الجديدة' : 'New password',
              // The rule is shown while typing, exactly as the backend accepts it.
              helperText: widget.staff
                  ? (ar ? '٨ حروف على الأقل' : 'At least 8 characters')
                  : (ar ? '٤ حروف أو أرقام كفاية، مفيش شروط تانية' : 'At least 4 characters, anything works'),
              prefixIcon: const Icon(Icons.lock)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: again,
            obscureText: hide,
            keyboardType: TextInputType.visiblePassword,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: ar ? 'تأكيد كلمة المرور' : 'Repeat the new password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                  icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => hide = !hide)),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(error!, style: TextStyle(color: Brand.heartRed, fontWeight: FontWeight.w700)),
          ],
          const SizedBox(height: 20),
          ElevatedButton(onPressed: _save, child: Text(ar ? 'حفظ' : 'Save')),
        ]),
      ),
    );
  }
}

/// Dashboard: the open forgotten-password requests.
class PasswordRequestsScreen extends StatefulWidget {
  const PasswordRequestsScreen({super.key});
  @override
  State<PasswordRequestsScreen> createState() => _PasswordRequestsScreenState();
}

class _PasswordRequestsScreenState extends State<PasswordRequestsScreen> {
  List<PasswordRequest>? items;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await apiPasswordReset.list();
      if (mounted) setState(() { items = list; error = null; });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  bool _canHandle(PasswordRequest r) => r.type == 'staff' ? session.can(Perm.users) : session.can(Perm.customers);

  Future<void> _issue(PasswordRequest r) async {
    try {
      final pw = r.type == 'staff' ? await apiPasswordReset.tempForStaff(r.userId) : await apiPasswordReset.tempForCustomer(r.userId);
      if (!mounted) return;
      await showTempPasswordDialog(context, pw, r.name);
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _dismiss(PasswordRequest r) async {
    try {
      await apiPasswordReset.dismiss(r.id);
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(ar ? 'طلبات كلمة المرور' : 'Password requests')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: items == null && error == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(16), children: [
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(error!, style: TextStyle(color: Brand.heartRed)),
                  ),
                if (items != null && items!.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Column(children: [
                      Icon(Icons.mark_email_read_outlined, size: 48, color: Brand.subtext(context)),
                      const SizedBox(height: 10),
                      Text(ar ? 'مفيش طلبات مفتوحة' : 'No open requests',
                          style: TextStyle(color: Brand.subtext(context), fontWeight: FontWeight.w700)),
                    ]),
                  ),
                for (final r in items ?? const <PasswordRequest>[])
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                            child: Text(r.name.isEmpty ? r.contact : r.name,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                                color: Brand.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
                            child: Text(r.type == 'staff' ? (ar ? 'موظف' : 'Staff') : (ar ? 'عميل' : 'Customer'),
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        Text(r.contact, textDirection: TextDirection.ltr, style: TextStyle(color: Brand.subtext(context))),
                        const SizedBox(height: 10),
                        if (_canHandle(r))
                          Row(children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _issue(r),
                                icon: const Icon(Icons.key, size: 18),
                                label: Text(ar ? 'كلمة مرور مؤقتة' : 'Temporary password'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () => _dismiss(r),
                              style: TextButton.styleFrom(foregroundColor: Brand.subtext(context)),
                              child: Text(ar ? 'تجاهل' : 'Dismiss'),
                            ),
                          ]),
                      ]),
                    ),
                  ),
              ]),
      ),
    );
  }
}
