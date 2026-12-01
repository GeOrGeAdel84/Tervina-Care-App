import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../data/repository.dart';
import '../i18n.dart';
import 'admin.dart';

class RequestFormScreen extends StatelessWidget {
  final String serviceName;
  const RequestFormScreen({super.key, this.serviceName = ''});

  @override
  Widget build(BuildContext context) {
    Widget field(String key, IconData icon, {int lines = 1}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            maxLines: lines,
            decoration: InputDecoration(labelText: i18n.t(key), prefixIcon: Icon(icon)),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(i18n.t('request_service'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        field('patient_name', Icons.person),
        field('phone_number', Icons.phone),
        field('address', Icons.home),
        Container(
          height: 110,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Brand.softBlue,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Brand.medicalBlue.withValues(alpha: .4)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.location_on, color: Brand.primary, size: 32),
            const SizedBox(height: 4),
            Text(i18n.t('set_location'), style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.primary)),
          ]),
        ),
        field('landmark', Icons.flag),
        field('symptoms', Icons.sick, lines: 3),
        field('notes', Icons.note, lines: 2),
        OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.add_photo_alternate),
          label: Text(i18n.t('attach_photos')),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        ),
        const SizedBox(height: 16),
        ElevatedButton(onPressed: () {}, child: Text(i18n.t('send_request'))),
      ]),
    );
  }
}

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const SizedBox(height: 24),
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(
                  Theme.of(context).brightness == Brightness.dark ? Brand.logoAssetGold : Brand.logoAsset,
                  width: 90, height: 90, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(Icons.home_filled, size: 90, color: Brand.primary)),
            ),
          ),
          const SizedBox(height: 16),
          Center(child: Text(i18n.isAr ? Brand.nameAr : Brand.nameEn,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.heading(context)))),
          const SizedBox(height: 6),
          Center(child: Text(i18n.t('login_subtitle'), textAlign: TextAlign.center,
              style: TextStyle(color: Brand.subtext(context)))),
          const SizedBox(height: 24),
          TextField(
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: i18n.t('phone_number'), prefixIcon: const Icon(Icons.phone)),
          ),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: () {}, child: Text(i18n.t('send_code'))),
          const SizedBox(height: 12),
          TextField(
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: i18n.t('enter_code'), prefixIcon: const Icon(Icons.lock)),
          ),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: () {}, child: Text(i18n.t('sign_in'))),
          const SizedBox(height: 8),
          TextButton(onPressed: () {}, child: Text(i18n.t('continue_guest'))),
          Center(child: Text(i18n.t('guest_note'), style: TextStyle(fontSize: 12, color: Brand.subtext(context)))),
        ]),
      ),
    );
  }
}

Color statusColor(RequestStatus s) => switch (s) {
      RequestStatus.review => Colors.orange,
      RequestStatus.quoted => Brand.medicalBlue,
      RequestStatus.accepted => Colors.green,
      RequestStatus.done => Brand.navy,
      RequestStatus.declined => Brand.heartRed,
    };

String statusLabel(RequestStatus s) => switch (s) {
      RequestStatus.review => i18n.t('status_review'),
      RequestStatus.quoted => i18n.t('status_quoted'),
      RequestStatus.accepted => i18n.t('status_accepted'),
      RequestStatus.done => i18n.t('status_done'),
      RequestStatus.declined => i18n.t('status_declined'),
    };

class MyRequestsScreen extends StatelessWidget {
  final CareRepository repo;
  const MyRequestsScreen({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return FutureBuilder<List<ServiceRequest>>(
      future: repo.myRequests(),
      builder: (context, snap) {
        final reqs = snap.data ?? const <ServiceRequest>[];
        if (snap.hasData && reqs.isEmpty) {
          return Center(child: Text(i18n.t('empty_requests')));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: reqs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final r = reqs[i];
            return Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                title: Text(ar ? r.serviceNameAr : r.serviceNameEn,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${r.patientName} · ${r.createdLabel}'),
                trailing: Chip(
                  label: Text(statusLabel(r.status),
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                  backgroundColor: statusColor(r.status),
                  padding: EdgeInsets.zero,
                ),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => RequestDetailScreen(request: r))),
              ),
            );
          },
        );
      },
    );
  }
}

class RequestDetailScreen extends StatelessWidget {
  final ServiceRequest request;
  const RequestDetailScreen({super.key, required this.request});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final quoted = request.status == RequestStatus.quoted;
    return Scaffold(
      appBar: AppBar(title: Text(ar ? request.serviceNameAr : request.serviceNameEn)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(i18n.t('your_price'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text(request.price == null ? '—' : '${request.price!.toStringAsFixed(0)} ${ar ? 'جنيه' : 'EGP'}',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Brand.heading(context))),
              ]),
              const Divider(height: 24),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(i18n.t('visit_time'), style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(quoted || request.visitTimeAr != null
                    ? (ar ? (request.visitTimeAr ?? '—') : (request.visitTimeEn ?? '—'))
                    : '—'),
              ]),
              const SizedBox(height: 8),
              Text(i18n.t('pay_note'), style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
            ]),
          ),
        ),
        if (quoted) ...[
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: ElevatedButton.icon(
                  onPressed: () {}, icon: const Icon(Icons.check), label: Text(i18n.t('accept'))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.close, color: Brand.heartRed),
                label: Text(i18n.t('decline'), style: const TextStyle(color: Brand.heartRed)),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    side: const BorderSide(color: Brand.heartRed)),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    Widget tile(IconData icon, String title, {Widget? trailing, VoidCallback? onTap}) => Card(
          child: ListTile(
            leading: Icon(icon, color: Brand.primary),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            trailing: trailing ?? const Icon(Icons.arrow_back_ios, size: 16),
            onTap: onTap,
          ),
        );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        tile(Icons.language, i18n.t('language'),
            trailing: Text(ar ? 'العربية' : 'English',
                style: TextStyle(fontWeight: FontWeight.w700, color: Brand.heading(context))),
            onTap: () => i18n.setLocale(ar ? 'en' : 'ar')),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.dark_mode, color: Brand.primary), const SizedBox(width: 14),
                Text(i18n.t('dark_mode'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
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
        ),
        const SizedBox(height: 8),
        tile(Icons.info, i18n.t('about_us')),
        const SizedBox(height: 8),
        tile(Icons.phone, i18n.t('contact_us')),
        const SizedBox(height: 8),
        tile(Icons.help, i18n.t('faq')),
        const SizedBox(height: 8),
        tile(Icons.privacy_tip, i18n.t('privacy')),
        const SizedBox(height: 8),
        tile(Icons.admin_panel_settings, ar ? 'دخول الأدمن' : 'Admin sign-in',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminLoginScreen()))),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Brand.softBlue, borderRadius: BorderRadius.circular(14)),
          child: Text(i18n.t('safety_line'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Brand.navy, height: 1.6)),
        ),
        const SizedBox(height: 12),
        Center(child: Text('${ar ? Brand.addressAr : Brand.addressEn} · ${Brand.phonePrimary}',
            style: TextStyle(fontSize: 11, color: Brand.subtext(context)))),
      ],
    );
  }
}

class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: AppBar(title: Text(i18n.t('contact_us'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(leading: const Icon(Icons.phone, color: Brand.primary), title: Text(Brand.phonePrimary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('call'))),
        ListTile(leading: const Icon(Icons.phone, color: Brand.primary), title: Text(Brand.phoneSecondary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('call'))),
        ListTile(leading: const Icon(Icons.chat, color: Brand.medicalBlue), title: Text(Brand.phonePrimary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('whatsapp'))),
        ListTile(leading: const Icon(Icons.location_on, color: Brand.heartRed), title: Text(ar ? Brand.addressAr : Brand.addressEn), subtitle: Text(ar ? Brand.coverageAr : Brand.coverageEn)),
      ]),
    );
  }
}
