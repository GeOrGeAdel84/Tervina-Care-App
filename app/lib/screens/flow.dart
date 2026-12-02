import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../config/api_config.dart';
import '../data/api_client.dart';
import '../data/repository.dart';
import '../i18n.dart';
import '../session.dart';

class RequestFormScreen extends StatefulWidget {
  final String serviceName;
  final String serviceId;
  const RequestFormScreen({super.key, this.serviceName = '', this.serviceId = ''});
  @override
  State<RequestFormScreen> createState() => _RequestFormScreenState();
}

class _RequestFormScreenState extends State<RequestFormScreen> {
  late final name = TextEditingController(text: session.name);
  late final phone = TextEditingController(text: session.phone);
  final address = TextEditingController();
  final landmark = TextEditingController();
  final symptoms = TextEditingController();
  final notes = TextEditingController();
  bool sending = false;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  /// Real mode: reuse the address saved from the customer's previous order.
  Future<void> _prefill() async {
    if (!useRealApi || api.token == null) return;
    try {
      final me = await api.get('/api/me') as Map;
      if (!mounted) return;
      if (address.text.isEmpty) address.text = (me['address'] as String?) ?? '';
      if (landmark.text.isEmpty) landmark.text = (me['landmark'] as String?) ?? '';
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    Widget field(String key, IconData icon, {int lines = 1, TextEditingController? c, TextInputType? kt}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: c,
            keyboardType: kt,
            maxLines: lines,
            decoration: InputDecoration(labelText: i18n.t(key), prefixIcon: Icon(icon)),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(i18n.t('request_service'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.serviceName.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(widget.serviceName,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Brand.heading(context))),
          ),
        field('patient_name', Icons.person, c: name),
        field('phone_number', Icons.phone, c: phone, kt: TextInputType.phone),
        field('address', Icons.home, c: address),
        Container(
          height: 110,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Brand.softBlue,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Brand.medicalBlue.withValues(alpha: .4)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.location_on, color: Brand.primary, size: 32),
            const SizedBox(height: 4),
            Text(i18n.t('set_location'), style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.primary)),
          ]),
        ),
        field('landmark', Icons.flag, c: landmark),
        field('symptoms', Icons.sick, lines: 3, c: symptoms),
        field('notes', Icons.note, lines: 2, c: notes),
        OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.add_photo_alternate),
          label: Text(i18n.t('attach_photos')),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: sending ? null : () async {
            if (useRealApi) {
              setState(() => sending = true);
              try {
                await appRepo.submitRequest({
                  'service_id': widget.serviceId,
                  'patient_name': name.text.trim(),
                  'phone': phone.text.trim(),
                  'address': address.text.trim(),
                  'landmark': landmark.text.trim(),
                  'symptoms': symptoms.text.trim(),
                  'notes': notes.text.trim(),
                });
              } on ApiException catch (e) {
                if (context.mounted) {
                  setState(() => sending = false);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                }
                return;
              }
            }
            if (!context.mounted) return;
            await showDialog<void>(
              context: context,
              builder: (c) => AlertDialog(
                icon: const Icon(Icons.check_circle, color: Colors.green, size: 40),
                content: Text(i18n.t('request_sent'), textAlign: TextAlign.center),
                actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(ar ? 'تمام' : 'OK'))],
              ),
            );
            if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
          },
          child: Text(i18n.t('send_request')),
        ),
      ]),
    );
  }
}

Color statusColor(RequestStatus s) => switch (s) {
      RequestStatus.review => Colors.orange,
      RequestStatus.quoted => Brand.medicalBlue,
      RequestStatus.accepted => Colors.green,
      RequestStatus.done => const Color(0xFF5C6BC0),
      RequestStatus.declined => Brand.heartRed,
    };

String statusLabel(RequestStatus s) => switch (s) {
      RequestStatus.review => i18n.t('status_review'),
      RequestStatus.quoted => i18n.t('status_quoted'),
      RequestStatus.accepted => i18n.t('status_accepted'),
      RequestStatus.done => i18n.t('status_done'),
      RequestStatus.declined => i18n.t('status_declined'),
    };

class MyRequestsScreen extends StatefulWidget {
  final CareRepository repo;
  const MyRequestsScreen({super.key, required this.repo});
  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  late Future<List<ServiceRequest>> _f = widget.repo.myRequests();
  void _reload() => setState(() => _f = widget.repo.myRequests());

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return FutureBuilder<List<ServiceRequest>>(
      future: _f,
      builder: (context, snap) {
        if (snap.hasError) {
          final e = snap.error;
          return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(e is ApiException ? e.message : '$e', textAlign: TextAlign.center)));
        }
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
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => RequestDetailScreen(request: r)));
                  if (mounted) _reload();
                },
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

  Future<void> _respond(BuildContext context, bool accept) async {
    try {
      await appRepo.respondToQuote(request.id, accept);
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    if (context.mounted) Navigator.pop(context);
  }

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
                  onPressed: () => _respond(context, true), icon: const Icon(Icons.check), label: Text(i18n.t('accept'))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _respond(context, false),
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

class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: AppBar(title: Text(i18n.t('contact_us'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(leading: Icon(Icons.phone, color: Brand.accent(context)), title: Text(Brand.phonePrimary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('call'))),
        ListTile(leading: Icon(Icons.phone, color: Brand.accent(context)), title: Text(Brand.phoneSecondary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('call'))),
        ListTile(leading: const Icon(Icons.chat, color: Brand.medicalBlue), title: Text(Brand.phonePrimary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('whatsapp'))),
        ListTile(leading: const Icon(Icons.location_on, color: Brand.heartRed), title: Text(ar ? Brand.addressAr : Brand.addressEn), subtitle: Text(ar ? Brand.coverageAr : Brand.coverageEn)),
      ]),
    );
  }
}
