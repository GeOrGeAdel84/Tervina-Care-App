import 'home_button.dart';
import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../config/api_config.dart';
import '../data/api_client.dart';
import '../data/attachments.dart';
import '../data/location.dart';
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
  final floor = TextEditingController();
  final apartment = TextEditingController();
  final when = TextEditingController();
  final symptoms = TextEditingController();
  final notes = TextEditingController();
  bool sending = false;
  bool locating = false;
  double? lat, lng;
  final List<PickedAttachment> files = [];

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

  /// Same rules as the server, checked first so the message is clear and in the user's language.
  String? _validate(bool ar) {
    if (name.text.trim().length < 2) return ar ? 'اكتب اسم المريض (حرفين على الأقل)' : 'Enter the patient name (at least 2 characters)';
    final digits = phone.text.replaceAll(RegExp(r'[^0-9٠-٩]'), '');
    if (digits.length < 10) return ar ? 'اكتب رقم موبايل صحيح' : 'Enter a valid phone number';
    if (address.text.trim().length < 3) return ar ? 'اكتب العنوان (٣ حروف على الأقل)' : 'Enter the address (at least 3 characters)';
    return null;
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _locate() async {
    setState(() => locating = true);
    try {
      final p = await captureLocation();
      if (!mounted) return;
      setState(() { lat = p.lat; lng = p.lng; });
    } on LocationException catch (e) {
      if (mounted) _toast(e.text(i18n.isAr));
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> _pick() async {
    try {
      final r = await pickAttachments(files.length);
      if (!mounted) return;
      setState(() => files.addAll(r.files));
      if (r.errorsAr.isNotEmpty) _toast((i18n.isAr ? r.errorsAr : r.errorsEn).join('\n'));
    } catch (_) {
      if (mounted) _toast(i18n.isAr ? 'تعذر فتح الملفات' : 'Could not open the file picker');
    }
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
      appBar: TAppBar(title: Text(i18n.t('request_service'))),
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
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Brand.softBlue,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: lat != null ? Colors.green : Brand.medicalBlue.withValues(alpha: .4)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: locating ? null : _locate,
            child: SizedBox(
              height: 110,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (locating)
                  const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3))
                else
                  Icon(lat != null ? Icons.check_circle : Icons.location_on, color: lat != null ? Colors.green : Brand.primary, size: 32),
                const SizedBox(height: 4),
                Text(
                  locating
                      ? (ar ? 'جاري تحديد موقعك...' : 'Getting your location...')
                      : lat != null ? (ar ? 'تم تسجيل الموقع (اضغط للتحديث)' : 'Location saved (tap to refresh)') : i18n.t('set_location'),
                  style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.primary)),
              ]),
            ),
          ),
        ),
        Row(children: [
          Expanded(child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(controller: floor, decoration: InputDecoration(labelText: ar ? 'الدور' : 'Floor', prefixIcon: const Icon(Icons.stairs))),
          )),
          const SizedBox(width: 10),
          Expanded(child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(controller: apartment, decoration: InputDecoration(labelText: ar ? 'رقم الشقة' : 'Apartment no.', prefixIcon: const Icon(Icons.meeting_room))),
          )),
        ]),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            key: const ValueKey('whenField'),
            controller: when,
            decoration: InputDecoration(
              labelText: ar ? 'الموعد المطلوب' : 'Preferred time',
              hintText: ar ? 'مثال: بكرة ٦ مساءً' : 'e.g. Tomorrow 6 PM',
              prefixIcon: const Icon(Icons.event),
            ),
          ),
        ),
        field('landmark', Icons.flag, c: landmark),
        field('symptoms', Icons.sick, lines: 3, c: symptoms),
        field('notes', Icons.note, lines: 2, c: notes),
        OutlinedButton.icon(
          onPressed: files.length >= maxAttachments ? null : _pick,
          icon: const Icon(Icons.add_photo_alternate),
          label: Text('${i18n.t('attach_photos')} (${files.length}/$maxAttachments)'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        ),
        for (var i = 0; i < files.length; i++)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: files[i].isPdf
                ? const Icon(Icons.picture_as_pdf, color: Colors.redAccent)
                : ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(files[i].bytes, width: 40, height: 40, fit: BoxFit.cover)),
            title: Text(files[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(sizeLabel(files[i].size)),
            trailing: IconButton(icon: const Icon(Icons.close), onPressed: sending ? null : () => setState(() => files.removeAt(i))),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(ar ? 'صور (JPG, PNG, WEBP) أو PDF، حتى $maxAttachments ملفات، كل ملف حتى $maxAttachmentMb ميجا'
              : 'Photos (JPG, PNG, WEBP) or PDF, up to $maxAttachments files, $maxAttachmentMb MB each',
              style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: sending ? null : () async {
            final problem = _validate(ar);
            if (problem != null) {
              _toast(problem);
              return;
            }
            if (useRealApi) {
              setState(() => sending = true);
              try {
                final ref = await appRepo.submitRequest({
                  'service_id': widget.serviceId,
                  'patient_name': name.text.trim(),
                  'phone': phone.text.trim(),
                  'address': address.text.trim(),
                  'landmark': landmark.text.trim(),
                  'floor': floor.text.trim(),
                  'apartment': apartment.text.trim(),
                  if (when.text.trim().isNotEmpty) 'preferred_time': when.text.trim(),
                  'symptoms': symptoms.text.trim(),
                  'notes': notes.text.trim(),
                  if (lat != null && lng != null) 'lat': lat!.toStringAsFixed(7),
                  if (lat != null && lng != null) 'lng': lng!.toStringAsFixed(7),
                });
                final failed = <String>[];
                for (final f in files) {
                  try {
                    await uploadAttachment(ref, f);
                  } on ApiException catch (e) {
                    failed.add('${f.name}: ${e.message}');
                  }
                }
                if (failed.isNotEmpty && context.mounted) {
                  _toast((ar ? 'تم إرسال الطلب لكن بعض الملفات لم تُرفع:\n' : 'Request sent, but some files were not uploaded:\n') + failed.join('\n'));
                }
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
            shellTab.value = 1; // My Orders, to follow the request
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
      appBar: TAppBar(title: Text(ar ? request.serviceNameAr : request.serviceNameEn)),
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
                Text(ar ? 'ميعاد الزيارة (مؤكد)' : 'Confirmed visit time', style: const TextStyle(fontWeight: FontWeight.w700)),
                Flexible(
                  child: Text(request.visitTimeAr != null && request.visitTimeAr!.isNotEmpty
                      ? (ar ? request.visitTimeAr! : (request.visitTimeEn ?? request.visitTimeAr!))
                      : (ar ? 'هنأكده معاك' : 'We will confirm it'),
                      textAlign: TextAlign.end),
                ),
              ]),
              if (request.preferredTime.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(ar ? 'الموعد المطلوب' : 'Requested time', style: TextStyle(color: Brand.subtext(context))),
                  Flexible(child: Text(request.preferredTime, textAlign: TextAlign.end, style: TextStyle(color: Brand.subtext(context)))),
                ]),
              ],
              const SizedBox(height: 8),
              Text(i18n.t('pay_note'), style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.assignment, size: 20, color: Brand.accent(context)), const SizedBox(width: 8),
                Text(ar ? 'تفاصيل الطلب' : 'Order details', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const Spacer(),
                Chip(
                  label: Text(statusLabel(request.status), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                  backgroundColor: statusColor(request.status), padding: EdgeInsets.zero,
                ),
              ]),
              const SizedBox(height: 6),
              for (final row in [
                (ar ? 'رقم الطلب' : 'Request no.', request.id),
                (ar ? 'الاسم' : 'Name', request.patientName),
                (ar ? 'الموبايل' : 'Phone', request.phone),
                (ar ? 'العنوان' : 'Address', request.address),
                (ar ? 'الدور' : 'Floor', request.floor),
                (ar ? 'رقم الشقة' : 'Apartment', request.apartment),
                (ar ? 'علامة مميزة' : 'Landmark', request.landmark),
                (ar ? 'الأعراض' : 'Symptoms', request.symptoms),
                (ar ? 'ملاحظات' : 'Notes', request.notes),
                (ar ? 'تاريخ الطلب' : 'Sent on', request.createdLabel),
              ])
                if (row.$2.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 92, child: Text(row.$1, style: TextStyle(color: Brand.subtext(context), fontSize: 13))),
                      Expanded(child: Text(row.$2, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4))),
                    ]),
                  ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  SizedBox(width: 92, child: Text(ar ? 'الموقع' : 'Location', style: TextStyle(color: Brand.subtext(context), fontSize: 13))),
                  Icon(request.hasLocation ? Icons.check_circle : Icons.location_off, size: 18, color: request.hasLocation ? Colors.green : Colors.grey),
                  const SizedBox(width: 6),
                  Text(request.hasLocation ? (ar ? 'تم تسجيله' : 'Saved') : (ar ? 'لم يتم تسجيله' : 'Not saved'), style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
              ),
              if (request.fileNames.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 92, child: Text(ar ? 'المرفقات' : 'Files', style: TextStyle(color: Brand.subtext(context), fontSize: 13))),
                    Expanded(child: Text(request.fileNames.join('\n'), style: const TextStyle(fontWeight: FontWeight.w600, height: 1.5))),
                  ]),
                ),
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
      appBar: TAppBar(title: Text(i18n.t('contact_us'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(leading: Icon(Icons.phone, color: Brand.accent(context)), title: Text(Brand.phonePrimary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('call'))),
        ListTile(leading: Icon(Icons.phone, color: Brand.accent(context)), title: Text(Brand.phoneSecondary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('call'))),
        ListTile(leading: const Icon(Icons.chat, color: Brand.medicalBlue), title: Text(Brand.phonePrimary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('whatsapp'))),
        ListTile(leading: const Icon(Icons.location_on, color: Brand.heartRed), title: Text(ar ? Brand.addressAr : Brand.addressEn), subtitle: Text(ar ? Brand.coverageAr : Brand.coverageEn)),
      ]),
    );
  }
}
