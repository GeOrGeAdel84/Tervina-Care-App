import 'home_button.dart';
import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../i18n.dart';
import '../session.dart';
import '../config/api_config.dart';
import '../data/api_client.dart';
import '../data/auth.dart';
import 'admin.dart';
import '../data/staff.dart';
import 'avatar.dart';
import 'flow.dart';
import 'addresses.dart';
import 'password_reset.dart';
import '../data/biometric_auth.dart';
import '../data/saved_session.dart';
import 'services_layout_screen.dart';

/// Order entry point: guests register (mock) first, members go straight to the form.
void startOrder(BuildContext context, String serviceName, {String serviceId = '', String prefillNotes = ''}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => session.isGuest
          ? RegisterToOrderScreen(serviceName: serviceName, serviceId: serviceId, prefillNotes: prefillNotes)
          : RequestFormScreen(serviceName: serviceName, serviceId: serviceId, prefillNotes: prefillNotes),
    ),
  );
}

Widget _logo(BuildContext context, {double size = 84}) => Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .22),
        child: Image.asset(
            Theme.of(context).brightness == Brightness.dark ? Brand.logoAssetGold : Brand.logoAsset,
            width: size, height: size, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Icon(Icons.home_filled, size: size, color: Brand.accent(context))),
      ),
    );

Widget _previewNote(BuildContext context, String ar, String en) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Brand.softBlue, borderRadius: BorderRadius.circular(12)),
      child: Text(i18n.isAr ? ar : en,
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Brand.navy, height: 1.6)),
    );

// ---------------------------------------------------------------- More tab

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: session, builder: (context, _) => _body(context));
  }

  Widget _body(BuildContext context) {
    final ar = i18n.isAr;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final line = Theme.of(context).dividerColor.withValues(alpha: .5);

    Widget row(IconData icon, String title, {Widget? trailing, VoidCallback? onTap, Key? key}) => InkWell(
          key: key,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Container(
                width: 38, height: 38,
                decoration: BoxDecoration(
                    color: Brand.primary.withValues(alpha: dark ? .22 : .10), borderRadius: BorderRadius.circular(11)),
                child: Icon(icon, size: 20, color: dark ? Brand.medicalBlue : Brand.primary),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              trailing ?? Icon(Icons.arrow_back_ios_new, size: 14, color: Brand.subtext(context)),
            ]),
          ),
        );
    Widget group(List<Widget> kids) => Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Column(children: [
            for (int i = 0; i < kids.length; i++) ...[
              if (i > 0) Divider(height: 1, indent: 14, endIndent: 14, color: line),
              kids[i],
            ],
          ]),
        );
    void info(String title, String body) => Navigator.push(
        context, MaterialPageRoute(builder: (_) => InfoScreen(title: title, body: body)));

    final who = session.isGuest ? (ar ? 'زائر' : 'Guest') : session.name;
    final sub = session.isGuest
        ? (ar ? 'سجّل الدخول لمتابعة طلباتك' : 'Sign in to follow your requests')
        : session.isAdmin
            ? (session.isSuper ? (ar ? 'مدير النظام' : 'Super admin') : (ar ? 'فريق التشغيل' : 'Operations team'))
            : session.phone.isEmpty ? '' : session.phone;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              UserAvatar(role: session.role, radius: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(who, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Brand.heading(context))),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(sub, textDirection: TextDirection.ltr == Directionality.of(context) ? null : null,
                        style: TextStyle(fontSize: 12.5, color: Brand.subtext(context))),
                  ],
                ]),
              ),
              if (session.isAdmin)
                IconButton(
                  tooltip: ar ? 'لوحة الإدارة' : 'Dashboard',
                  icon: const Icon(Icons.dashboard_customize),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminStatsScreen())),
                ),
            ]),
          ),
        ),
        group([
          row(Icons.language, i18n.t('language'),
              trailing: Text(ar ? 'العربية' : 'English',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Brand.subtext(context))),
              onTap: () => i18n.setLocale(ar ? 'en' : 'ar')),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 38, height: 38,
                  decoration: BoxDecoration(
                      color: Brand.primary.withValues(alpha: dark ? .22 : .10), borderRadius: BorderRadius.circular(11)),
                  child: Icon(Icons.dark_mode, size: 20, color: dark ? Brand.medicalBlue : Brand.primary),
                ),
                const SizedBox(width: 14),
                Text(i18n.t('dark_mode'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: ThemeMode.system, label: Text(ar ? 'النظام' : 'System')),
                    ButtonSegment(value: ThemeMode.dark, label: Text(ar ? 'داكن' : 'Dark')),
                    ButtonSegment(value: ThemeMode.light, label: Text(ar ? 'فاتح' : 'Light')),
                  ],
                  selected: {i18n.themeMode},
                  onSelectionChanged: (v) => i18n.setThemeMode(v.first),
                ),
              ),
            ]),
          ),
        ]),
        if (!session.isAdmin)
          group([row(Icons.grid_view_rounded, ar ? 'شكل الخدمات' : 'Services style', key: const ValueKey('servicesLayoutRow'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ServicesLayoutScreen())))]),
        if (!session.isGuest) const _SecurityRows(),
        if (session.role == Role.patient)
          group([row(Icons.location_on_rounded, ar ? 'عناويني' : 'My addresses', key: const ValueKey('myAddressesRow'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyAddressesScreen())))]),
        if (session.isAdmin && (session.can(Perm.customers) || session.can(Perm.users)))
          group([
            row(Icons.key_rounded, ar ? 'طلبات كلمة المرور' : 'Password requests',
                key: const ValueKey('passwordRequestsRow'),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PasswordRequestsScreen())))
          ]),
        group([
          row(Icons.star_rounded, ar ? 'تقييم التطبيق' : 'Rate the app', onTap: () => _toast(context, ar ? 'هيفتح صفحة التقييم في المتجر' : 'Opens the store rating page')),
          row(Icons.share, ar ? 'مشاركة التطبيق' : 'Share the app', onTap: () => _toast(context, ar ? 'هيفتح قائمة المشاركة' : 'Opens the share sheet')),
        ]),
        group([
          row(Icons.info, i18n.t('about_us'), key: const ValueKey('aboutRow'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen()))),
          row(Icons.phone, i18n.t('contact_us'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactScreen()))),
          row(Icons.help, i18n.t('faq'), onTap: () => info(i18n.t('faq'), _faq(ar))),
        ]),
        group([
          row(Icons.privacy_tip, i18n.t('privacy'), onTap: () => info(i18n.t('privacy'), _privacy(ar))),
          row(Icons.description, ar ? 'الشروط والأحكام' : 'Terms and conditions', onTap: () => info(ar ? 'الشروط والأحكام' : 'Terms and conditions', _terms(ar))),
        ]),
        const SizedBox(height: 4),
        if (session.isGuest)
          ElevatedButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignInScreen())),
            child: Text(ar ? 'تسجيل الدخول' : 'Sign in'),
          )
        else
          OutlinedButton.icon(
            onPressed: session.logout,
            icon: const Icon(Icons.logout),
            label: Text(ar ? 'تسجيل الخروج' : 'Sign out'),
            style: OutlinedButton.styleFrom(
                foregroundColor: Brand.heartRed, side: const BorderSide(color: Brand.heartRed), minimumSize: const Size.fromHeight(52)),
          ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Brand.softBlue, borderRadius: BorderRadius.circular(14)),
          child: Text(i18n.t('safety_line'),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Brand.navy, height: 1.6)),
        ),
        const SizedBox(height: 12),
        Center(child: Text('${ar ? Brand.addressAr : Brand.addressEn} · ${Brand.phonePrimary}',
            style: TextStyle(fontSize: 11, color: Brand.subtext(context)))),
      ],
    );
  }
}

/// Security block in the More tab: the fingerprint lock and the remembered sign-in.
/// Hidden completely when the phone has no fingerprint reader and nothing is saved, so the
/// screen looks exactly as before on a device that cannot use it.
class _SecurityRows extends StatefulWidget {
  const _SecurityRows();
  @override
  State<_SecurityRows> createState() => _SecurityRowsState();
}

class _SecurityRowsState extends State<_SecurityRows> {
  bool _loaded = false;
  bool _available = false;
  bool _lock = false;
  bool _hasLogin = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final available = await biometricAvailable();
    final lock = await biometricLockEnabled();
    final saved = await readSavedLogin();
    if (!mounted) return;
    setState(() {
      _available = available;
      _lock = lock;
      _hasLogin = saved != null;
      _loaded = true;
    });
  }

  Future<void> _toggleLock(bool on) async {
    final ar = i18n.isAr;
    if (on) {
      final ok = await askBiometric(ar ? 'أكد البصمة عشان نقفل التطبيق بيها' : 'Confirm your fingerprint to lock the app with it');
      if (!ok) {
        if (mounted) {
          _toast(context, ar ? 'مقدرناش نتأكد من البصمة، القفل فضل مقفول' : 'We could not confirm it, the lock stays off');
        }
        return;
      }
    }
    await setBiometricLock(on);
    if (mounted) setState(() => _lock = on);
  }

  Future<void> _forgetLogin() async {
    final ar = i18n.isAr;
    await clearSavedLogin();
    if (!mounted) return;
    setState(() => _hasLogin = false);
    _toast(context, ar ? 'مسحنا بيانات الدخول المحفوظة' : 'Saved sign-in cleared');
  }

  Widget _line(BuildContext context, IconData icon, String title,
      {String? sub, Widget? trailing, VoidCallback? onTap, Key? key}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
                color: Brand.primary.withValues(alpha: dark ? .22 : .10), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 20, color: dark ? Brand.medicalBlue : Brand.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              if (sub != null)
                Text(sub, style: TextStyle(fontSize: 11.5, color: Brand.subtext(context), height: 1.4)),
            ]),
          ),
          if (trailing != null) trailing,
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || (!_available && !_hasLogin)) return const SizedBox.shrink();
    final ar = i18n.isAr;
    final line = Theme.of(context).dividerColor.withValues(alpha: .5);
    final rows = <Widget>[
      if (_available)
        _line(context, Icons.fingerprint, ar ? 'فتح التطبيق بالبصمة' : 'Unlock with fingerprint',
            key: const ValueKey('biometricRow'),
            sub: ar
                ? 'بصمة أو باسورد الموبايل بدل ما تكتب كلمة المرور كل مرة'
                : 'Fingerprint or phone passcode instead of typing the password',
            trailing: Switch(value: _lock, onChanged: _toggleLock)),
      if (_hasLogin)
        _line(context, Icons.key_off_rounded, ar ? 'مسح بيانات الدخول المحفوظة' : 'Clear saved sign-in',
            key: const ValueKey('clearSavedLoginRow'),
            onTap: _forgetLogin,
            trailing: Icon(Icons.arrow_back_ios_new, size: 14, color: Brand.subtext(context))),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(children: [
        for (int i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, indent: 14, endIndent: 14, color: line),
          rows[i],
        ],
      ]),
    );
  }
}

void _toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));

String _faq(bool ar) => ar
    ? 'إزاي أطلب خدمة؟\nاختار الخدمة واضغط اطلب الخدمة، وسجل اسمك ورقمك، وابعت الطلب.\n\nإمتى أعرف السعر؟\nبعد ما نراجع طلبك بنبعتلك السعر والميعاد، وانت اللي بتوافق.\n\nإزاي أدفع؟\nكاش عند الزيارة أو أونلاين.\n\nلو الحالة طارئة؟\nاتصل بالإسعاف على ١٢٣ فورًا.'
    : 'How do I request a service?\nPick a service, tap Request, enter your name and number, and send.\n\nWhen do I see the price?\nAfter we review your request we send the price and appointment, and you approve.\n\nHow do I pay?\nCash at the visit or online.\n\nIs it an emergency?\nCall 123 right away.';

String _privacy(bool ar) => ar
    ? 'نص تجريبي للتصميم. هنكتب سياسة الخصوصية النهائية قبل الإطلاق.\n\nبنستخدم اسمك ورقم موبايلك وعنوانك لتنفيذ طلبك بس.'
    : 'Placeholder text for the design. The final privacy policy is written before launch.\n\nWe use your name, number and address only to carry out your request.';

String _terms(bool ar) => ar
    ? 'نص تجريبي للتصميم. هنكتب الشروط والأحكام النهائية قبل الإطلاق.\n\nالتطبيق بينظم طلبات الخدمات الطبية ولا يقدم تشخيصًا آليًا.'
    : 'Placeholder text for the design. The final terms are written before launch.\n\nThe app organises medical service requests and gives no automated diagnosis.';

/// An extra titled block on the About page (for example the care home "الدار" once its details are ready).
class AboutSection {
  final String titleAr, titleEn;
  final List<String> paragraphsAr, paragraphsEn;
  const AboutSection(this.titleAr, this.titleEn, this.paragraphsAr, this.paragraphsEn);
}

/// Add sections here and they appear under the main text. Empty for now: the care home details come later.
const List<AboutSection> aboutExtraSections = [];

/// "من نحن": brand header (logo, name, tagline) and the short About text.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final paras = ar
        ? const [
            'تيرفينا للرعاية الطبية، رعاية صحية متكاملة وتمريض منزلي خاص، من قلب الزيتون بالقاهرة.',
            'إحنا بنوصّل الرعاية الصحية لحد باب بيتك: تمريض منزلي متخصص، متابعة للمرضى وكبار السن، وخدمات طبية تطلبها من التطبيق في دقائق. هدفنا نوفّر عليك وعلى أسرتك مشوار المستشفى وساعات الانتظار، وتوصلك الرعاية في بيتك وفي الوقت اللي يناسبك.',
            'بنؤمن إن الرعاية الكويسة تبدأ بالاطمئنان: تطلب الخدمة من التطبيق، فريقنا يراجع طلبك، ويوصلك السعر والموعد بوضوح قبل ما توافق. مفيش مفاجآت.',
          ]
        : const [
            'Tervena Home Care: integrated healthcare and private home nursing, from the heart of El-Zeitoun, Cairo.',
            'We bring healthcare to your door: specialised home nursing, follow-up for patients and the elderly, and medical services you request from the app in minutes. Our aim is to save you and your family the trip to the hospital and the hours of waiting, with care at home at a time that suits you.',
            'We believe good care starts with peace of mind: you request the service in the app, our team reviews it, and you get the price and the visit time clearly before you agree. No surprises.',
          ];
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(i18n.t('about_us'))),
      body: ListView(key: const ValueKey('aboutBody'), padding: const EdgeInsets.all(20), children: [
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: dark ? Brand.nightNavy : Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            padding: EdgeInsets.all(dark ? 8 : 6),
            child: Image.asset(dark ? Brand.logoAssetGold : Brand.logoAsset, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(Icons.home_filled, size: 48, color: Brand.accent(context))),
          ),
        ),
        const SizedBox(height: 14),
        Center(child: Text(ar ? Brand.nameAr : Brand.nameEn, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Brand.heading(context)))),
        const SizedBox(height: 4),
        Center(child: Text(ar ? Brand.taglineAr : Brand.taglineEn, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Brand.subtext(context)))),
        const SizedBox(height: 22),
        Text(ar ? 'من نحن' : 'About us', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Brand.heading(context))),
        const SizedBox(height: 10),
        for (final t in paras) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(t, style: const TextStyle(height: 1.9, fontSize: 15))),
        for (final sec in aboutExtraSections) ...[
          const SizedBox(height: 8),
          Text(ar ? sec.titleAr : sec.titleEn, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Brand.heading(context))),
          const SizedBox(height: 10),
          for (final t in (ar ? sec.paragraphsAr : sec.paragraphsEn)) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(t, style: const TextStyle(height: 1.9, fontSize: 15))),
        ],
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Brand.accent(context).withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
          child: Text(ar ? 'صحتك وراحتك أولويتنا.' : 'Your health and comfort are our priority.',
              textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Brand.heading(context))),
        ),
      ]),
    );
  }
}

class InfoScreen extends StatelessWidget {
  final String title, body;
  const InfoScreen({super.key, required this.title, required this.body});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: TAppBar(leading: const BackButton(), title: Text(title)),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Text(body, style: const TextStyle(height: 1.9, fontSize: 15)),
        ]),
      );
}

// ---------------------------------------------------------------- sign in

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final id = TextEditingController(text: devPrefill(devUser));
  final pass = TextEditingController(text: devPrefill(devPass));
  bool hide = true;
  bool remember = false;

  @override
  void initState() {
    super.initState();
    _loadRemembered();
  }

  /// Fills the form again if the user asked us to remember it last time.
  Future<void> _loadRemembered() async {
    final saved = await readSavedLogin();
    if (saved == null || !mounted) return;
    setState(() {
      if (id.text.isEmpty) id.text = saved.id;
      if (pass.text.isEmpty) pass.text = saved.pass;
      remember = true;
    });
  }

  Future<void> _rememberLogin() async {
    if (remember) {
      await saveLogin(id.text.trim(), pass.text);
    } else {
      await clearSavedLogin();
    }
  }

  bool get isPhone => RegExp(r'^[0-9٠-٩+\s]+$').hasMatch(id.text.trim());
  bool get isStaff => id.text.trim().isNotEmpty && !isPhone;

  Future<void> _realSignIn() async {
    final ar = i18n.isAr;
    try {
      if (isStaff) {
        final ch = await apiAuth.startStaffLogin(id.text.trim(), pass.text);
        await _rememberLogin();
        if (!mounted) return;
        if (ch.signedIn) {
          // Admin authenticator step is off for the testing period: the password was enough.
          shellTab.value = 0;
          Navigator.popUntil(context, (r) => r.isFirst);
          if (session.mustChangePassword) {
            Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
              builder: (_) => SetPasswordScreen(staff: true, currentPassword: pass.text),
              fullscreenDialog: true,
            ));
          }
          return;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OtpScreen(
              subtitle: ar ? 'اكتب كود التحقق' : 'Enter your verification code',
              phone: id.text.trim(),
              onVerify: (code) => apiAuth.verifyStaffOtp(ch, code),
              onDone: () {
                shellTab.value = 0;
                Navigator.popUntil(context, (r) => r.isFirst);
                if (session.mustChangePassword) {
                  Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
                    builder: (_) => SetPasswordScreen(staff: true, currentPassword: pass.text),
                    fullscreenDialog: true,
                  ));
                }
              },
            ),
          ),
        );
      } else {
        final mustChange = await apiAuth.loginCustomer(phone: id.text.trim(), password: pass.text);
        await _rememberLogin();
        if (!mounted) return;
        session.mustChangePassword = mustChange;
        shellTab.value = 0;
        Navigator.popUntil(context, (r) => r.isFirst);
        if (mustChange) {
          Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
            builder: (_) => SetPasswordScreen(staff: false, currentPassword: pass.text),
            fullscreenDialog: true,
          ));
        }
      }
    } on ApiException catch (e) {
      if (mounted) _toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton()),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          _logo(context),
          const SizedBox(height: 16),
          Center(child: Text(ar ? 'تسجيل الدخول' : 'Sign in',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.heading(context)))),
          const SizedBox(height: 6),
          Center(child: Text(ar ? 'رقم الموبايل وكلمة المرور، أو اسم المستخدم لو من فريق التشغيل' : 'Mobile number and password, or your username if you are on the operations team',
              textAlign: TextAlign.center, style: TextStyle(color: Brand.subtext(context), height: 1.5))),
          const SizedBox(height: 26),
          TextField(
            controller: id,
            keyboardType: TextInputType.emailAddress, // Latin keyboard: phone digits or a username
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
                labelText: ar ? 'رقم الموبايل أو اسم المستخدم' : 'Mobile number or username', prefixIcon: const Icon(Icons.person)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: pass,
            obscureText: hide,
            keyboardType: TextInputType.visiblePassword,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: ar ? 'كلمة المرور' : 'Password',
              prefixIcon: const Icon(Icons.lock),
              suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => hide = !hide)),
            ),
          ),
          const SizedBox(height: 6),
          CheckboxListTile(
            key: const ValueKey('rememberLogin'),
            value: remember,
            onChanged: (v) => setState(() => remember = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(ar ? 'تذكر بيانات الدخول على الجهاز' : 'Remember my sign-in on this device',
                style: const TextStyle(fontSize: 13)),
            subtitle: Text(ar ? 'بتتحفظ مشفرة على الموبايل بس، وبتمسحها من الإعدادات في أي وقت' : 'Stored encrypted on this phone only, and you can clear it from settings',
                style: TextStyle(fontSize: 11, color: Brand.subtext(context))),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: id.text.trim().isEmpty || pass.text.isEmpty
                ? null
                : () async {
                    if (useRealApi) {
                      await _realSignIn();
                      return;
                    }
                    if (isStaff) {
                      final u = findStaff(id.text, pass.text);
                      if (u == null || !u.active) {
                        _toast(context, u != null ? (ar ? 'الحساب موقوف' : 'This account is disabled') : (ar ? 'اسم المستخدم أو كلمة المرور غير صحيحة' : 'Wrong username or password'));
                        return;
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OtpScreen(
                            subtitle: ar ? 'بعتنا كود التحقق لجهاز الإدارة' : 'We sent the code to the admin device',
                            phone: u.username,
                            expected: demoOtp,
                            onDone: () {
                              session.loginStaff(u);
                              shellTab.value = 0;
                              Navigator.popUntil(context, (r) => r.isFirst);
                            },
                          ),
                        ),
                      );
                    } else {
                      session.loginPatient(phoneNumber: id.text.trim());
                      shellTab.value = 0;
                      Navigator.popUntil(context, (r) => r.isFirst);
                    }
                  },
            child: Text(ar ? 'دخول' : 'Sign in'),
          ),
          const SizedBox(height: 8),
          if (!isStaff)
            Center(
              child: TextButton(
                key: const ValueKey('forgotPasswordButton'),
                onPressed: () => showForgotPasswordSheet(context),
                child: Text(ar ? 'نسيت كلمة المرور؟' : 'Forgot your password?'),
              ),
            ),
          Center(
            child: TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterToOrderScreen())),
              child: Text(ar ? 'عميل جديد؟ سجّل حساب' : 'New customer? Create an account'),
            ),
          ),
          const SizedBox(height: 8),
          if (!useRealApi) _previewNote(context, 'نسخة معاينة للتصميم، ومفيش حاجة بتتسجل. العميل: أي رقم وكلمة مرور. الإدارة: admin / 123456 ثم الكود 1234 (مدير النظام). حسابات تانية: mona و ahmed بنفس كلمة المرور.',
              'Design preview, nothing is stored. Customer: any number and password. Admin: admin / 123456 then code 1234 (super admin). Other demo staff: mona and ahmed with the same password.'),
        ]),
      ),
    );
  }
}

class OtpScreen extends StatefulWidget {
  final String phone;
  final String? subtitle;
  final VoidCallback onDone;
  final String? expected;
  final Future<void> Function(String code)? onVerify; // real backend check
  const OtpScreen({super.key, required this.phone, required this.onDone, this.subtitle, this.expected, this.onVerify});
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  late final code = TextEditingController(text: widget.onVerify != null ? devPrefill(devOtp) : '');
  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton()),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          _logo(context),
          const SizedBox(height: 16),
          Center(child: Text(ar ? 'كود التحقق' : 'Verification code',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.heading(context)))),
          const SizedBox(height: 6),
          Center(child: Text(widget.subtitle ?? (ar ? 'بعتنا كود على الرقم' : 'We sent a code to'),
              style: TextStyle(color: Brand.subtext(context)))),
          const SizedBox(height: 4),
          Center(child: Directionality(textDirection: TextDirection.ltr,
              child: Text(widget.phone, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)))),
          const SizedBox(height: 24),
          Directionality(
            textDirection: TextDirection.ltr,
            child: TextField(
              controller: code,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: widget.onVerify != null ? 8 : 4,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 18),
              decoration: const InputDecoration(counterText: '', hintText: '• • • •'),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () async {
              if (widget.onVerify != null) {
                try {
                  await widget.onVerify!(code.text.trim());
                } on ApiException catch (e) {
                  if (context.mounted) _toast(context, e.message);
                  return;
                }
                widget.onDone();
                return;
              }
              if (widget.expected != null && code.text.trim() != widget.expected) {
                _toast(context, ar ? 'الكود غير صحيح' : 'Wrong code');
                return;
              }
              widget.onDone();
            },
            child: Text(ar ? 'تأكيد' : 'Confirm'),
          ),
          Center(child: TextButton(onPressed: () {}, child: Text(ar ? 'إعادة إرسال الكود' : 'Resend code'))),
          const SizedBox(height: 8),
          if (widget.onVerify == null) _previewNote(context, widget.expected != null ? 'نسخة معاينة: كود التجربة $demoOtp' : 'نسخة معاينة: أي كود بيتقبل.', widget.expected != null ? 'Design preview: demo code is $demoOtp' : 'Design preview: any code is accepted.'),
        ]),
      ),
    );
  }
}

// ------------------------------------------------- register when ordering

class RegisterToOrderScreen extends StatefulWidget {
  final String serviceName;
  final String serviceId;
  final String prefillNotes;
  const RegisterToOrderScreen({super.key, this.serviceName = '', this.serviceId = '', this.prefillNotes = ''});
  @override
  State<RegisterToOrderScreen> createState() => _RegisterToOrderScreenState();
}

class _RegisterToOrderScreenState extends State<RegisterToOrderScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final pass = TextEditingController();
  bool hide = true;

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final ordering = widget.serviceName.isNotEmpty;
    final ok = name.text.trim().isNotEmpty && phone.text.trim().isNotEmpty && pass.text.isNotEmpty;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton()),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          _logo(context),
          const SizedBox(height: 16),
          Center(child: Text(ordering ? (ar ? 'سجّل بياناتك لإرسال الطلب' : 'Register to send your request') : (ar ? 'حساب جديد' : 'Create an account'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Brand.heading(context)))),
          const SizedBox(height: 6),
          if (ordering)
            Center(child: Text(widget.serviceName, style: TextStyle(color: Brand.subtext(context), fontWeight: FontWeight.w700))),
          const SizedBox(height: 4),
          Center(child: Text(ar ? 'تقدر تتصفح التطبيق من غير حساب، والتسجيل بس وقت الطلب' : 'You can browse without an account. Registration is only needed to place a request.',
              textAlign: TextAlign.center, style: TextStyle(color: Brand.subtext(context), fontSize: 13, height: 1.5))),
          const SizedBox(height: 24),
          TextField(
            controller: name,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: ar ? 'الاسم' : 'Name', prefixIcon: const Icon(Icons.badge)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: ar ? 'رقم الموبايل' : 'Mobile number', prefixIcon: const Icon(Icons.phone)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: pass,
            obscureText: hide,
            keyboardType: TextInputType.visiblePassword,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: ar ? 'كلمة المرور' : 'Password',
              helperText: useRealApi
                  ? (ar ? '٤ حروف أو أرقام كفاية' : 'At least 4 characters')
                  : (ar ? 'أي كلمة مرور، ممكن تكون رقم موبايلك' : 'Any password, it can be your mobile number'),
              prefixIcon: const Icon(Icons.lock),
              suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => hide = !hide)),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: !ok
                ? null
                : () async {
                    if (useRealApi) {
                      try {
                        await apiAuth.registerCustomer(name: name.text.trim(), phone: phone.text.trim(), password: pass.text);
                      } on ApiException catch (e) {
                        if (context.mounted) _toast(context, e.message);
                        return;
                      }
                      if (!context.mounted) return;
                    } else {
                      session.loginPatient(phoneNumber: phone.text.trim(), fullName: name.text.trim());
                    }
                    if (ordering) {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => RequestFormScreen(serviceName: widget.serviceName, serviceId: widget.serviceId, prefillNotes: widget.prefillNotes)),
                        (r) => r.isFirst,
                      );
                    } else {
                      shellTab.value = 0;
                      Navigator.popUntil(context, (r) => r.isFirst);
                    }
                  },
            child: Text(ordering ? (ar ? 'تسجيل ومتابعة الطلب' : 'Register and continue') : (ar ? 'تسجيل' : 'Register')),
          ),
          const SizedBox(height: 16),
          if (!useRealApi) _previewNote(context, 'نسخة معاينة للتصميم: مفيش حاجة بتتسجل.', 'Design preview: nothing is stored.'),
        ]),
      ),
    );
  }
}
