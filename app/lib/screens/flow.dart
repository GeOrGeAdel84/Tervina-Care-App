import 'home_button.dart';
import 'visit_picker.dart';
import 'addresses.dart';
import 'location_map.dart';
import 'package:flutter/material.dart';
import '../widgets/skeleton.dart';
import '../config/brand.dart';
import '../config/api_config.dart';
import '../data/api_client.dart';
import '../data/contact.dart';
import '../data/addresses.dart';
import '../data/attachments.dart';
import '../data/care_gender.dart';
import '../data/location.dart';
import '../data/repository.dart';
import '../i18n.dart';
import '../session.dart';

class RequestFormScreen extends StatefulWidget {
  final String serviceName;
  final String serviceId;
  /// Notes the previous screen already knows (a rental list, a care shift): editable, not locked.
  final String prefillNotes;
  const RequestFormScreen({super.key, this.serviceName = '', this.serviceId = '', this.prefillNotes = ''});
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
  late String? gender = careGender.value;
  String? patientGender; // shared care-home rooms
  bool locating = false;
  double? lat, lng;
  final List<PickedAttachment> files = [];
  SavedAddress? chosen; // a saved address is used as is; null = the fields below are a new address
  bool addingNew = false;
  bool makeDefault = false;

  bool get _signedIn => session.role == Role.patient;

  @override
  void initState() {
    super.initState();
    if (widget.prefillNotes.isNotEmpty) notes.text = widget.prefillNotes;
    _loadAddresses();
  }

  /// Saved addresses: the default one is preselected, so the customer does not retype it.
  Future<void> _loadAddresses() async {
    if (!_signedIn) return;
    try {
      await addresses.load();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      if (!addingNew && chosen == null) chosen = addresses.defaultAddress;
    });
  }

  Future<void> _changeAddress() async {
    // One saved address = nothing to choose: "another address" goes straight to the new-address fields,
    // and "use saved" goes straight back to it.
    final AddressChoice? r;
    if (addresses.items.length == 1) {
      r = chosen == null ? AddressChoice(addresses.items.first) : const AddressChoice(null);
    } else {
      r = await pickAddress(context, selectedId: chosen?.id);
    }
    if (r == null || !mounted) return;
    setState(() {
      if (r!.addNew) {
        chosen = null;
        addingNew = true;
        for (final c in [address, landmark, floor, apartment]) { c.clear(); }
        lat = lng = null;
        makeDefault = false;
      } else {
        chosen = r.address;
        addingNew = false;
      }
    });
  }


  /// Same rules as the server, checked first so the message is clear and in the user's language.
  String? _validate(bool ar) {
    if (name.text.trim().length < 2) return ar ? 'اكتب اسم المريض (حرفين على الأقل)' : 'Enter the patient name (at least 2 characters)';
    final digits = phone.text.replaceAll(RegExp(r'[^0-9٠-٩]'), '');
    if (digits.length < 10) return ar ? 'اكتب رقم موبايل صحيح' : 'Enter a valid phone number';
    if (chosen == null && address.text.trim().length < 3) return ar ? 'اكتب العنوان (٣ حروف على الأقل)' : 'Enter the address (at least 3 characters)';
    if (isCareService(widget.serviceId) && gender == null) return ar ? 'اختار نوع مقدم الرعاية: ذكر أو أنثى' : 'Choose the caregiver gender';
    if (isSharedRoom(widget.serviceId) && patientGender == null) return ar ? 'اختار نوع المريض: ذكر أو أنثى' : 'Choose the patient gender';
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
        if (isCareService(widget.serviceId)) Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: careGender.value != null
              // Chosen before the order started: shown, never editable.
              ? Container(
                  key: const ValueKey('care_gender_locked'),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(color: Brand.softBlue, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    Icon(careGender.value == 'male' ? Icons.man : Icons.woman, color: Brand.primary),
                    const SizedBox(width: 8),
                    Text(ar ? 'مقدم الرعاية: ${careGenderLabel(careGender.value!, ar)}' : 'Caregiver: ${careGenderLabel(careGender.value!, ar)}',
                        style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.primary)),
                    const Spacer(),
                    const Icon(Icons.lock_outline, size: 18, color: Brand.primary),
                  ]),
                )
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ar ? 'مقدم الرعاية *' : 'Caregiver *', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    key: const ValueKey('care_gender'),
                    emptySelectionAllowed: true,
                    segments: [
                      ButtonSegment(value: 'male', icon: const Icon(Icons.man), label: Text(careGenderLabel('male', ar))),
                      ButtonSegment(value: 'female', icon: const Icon(Icons.woman), label: Text(careGenderLabel('female', ar))),
                    ],
                    selected: {if (gender != null) gender!},
                    onSelectionChanged: (v) => setState(() => gender = v.isEmpty ? null : v.first),
                  ),
                ]),
        ),
        field('patient_name', Icons.person, c: name),
        if (isSharedRoom(widget.serviceId)) Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ar ? 'نوع المريض * (الغرف المشتركة لنفس النوع)' : 'Patient gender * (shared rooms are same-gender)',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              key: const ValueKey('patient_gender'),
              emptySelectionAllowed: true,
              segments: [
                ButtonSegment(value: 'male', icon: const Icon(Icons.man), label: Text(careGenderLabel('male', ar))),
                ButtonSegment(value: 'female', icon: const Icon(Icons.woman), label: Text(careGenderLabel('female', ar))),
              ],
              selected: {if (patientGender != null) patientGender!},
              onSelectionChanged: (v) => setState(() => patientGender = v.isEmpty ? null : v.first),
            ),
          ]),
        ),
        field('phone_number', Icons.phone, c: phone, kt: TextInputType.phone),
        if (chosen != null) ...[
          AddressCard(a: chosen!, selected: true),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('changeAddress'),
            onPressed: _changeAddress,
            icon: const Icon(Icons.swap_horiz),
            label: Text(addresses.items.length > 1 ? (ar ? 'تغيير / عنوان آخر' : 'Change / another address') : (ar ? 'إضافة عنوان آخر' : 'Add another address')),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          ),
          const SizedBox(height: 12),
        ] else ...[
          if (_signedIn && addresses.items.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _changeAddress,
                icon: const Icon(Icons.bookmark_border),
                label: Text(ar ? 'اختيار عنوان محفوظ' : 'Use a saved address'),
              ),
            ),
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
          if (lat != null && lng != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: LocationMap(lat: lat!, lng: lng!, height: 130)),
          if (_signedIn) ...[
            if (addresses.items.isNotEmpty)
              CheckboxListTile(
                key: const ValueKey('makeDefault'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: makeDefault,
                onChanged: (v) => setState(() => makeDefault = v == true),
                title: Text(ar ? 'اجعله العنوان الافتراضي' : 'Make this my default address'),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: Text(ar ? 'هنحفظ العنوان ده تلقائي كـ"العنوان الافتراضي" ويظهر في طلباتك الجاية.' : 'This address is saved automatically as your default address.',
                    style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
              ),
            const SizedBox(height: 8),
          ],
          // landmark lives with the address
          field('landmark', Icons.flag, c: landmark),
        ],
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: VisitTimeField(
            controller: when,
            clearable: true,
            onChanged: () => setState(() {}),
            label: ar ? 'الموعد المطلوب (اختياري)' : 'Preferred time (optional)',
          ),
        ),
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
                : ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(files[i].bytes, width: 40, height: 40, fit: BoxFit.cover, cacheWidth: 120, gaplessPlayback: true)),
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
                  if (isSharedRoom(widget.serviceId) && patientGender != null) 'patient_gender': patientGender!,
                  if (isCareService(widget.serviceId) && gender != null) 'caregiver_gender': gender!,
                  'patient_name': name.text.trim(),
                  'phone': phone.text.trim(),
                  'address': chosen?.address ?? address.text.trim(),
                  'landmark': chosen?.landmark ?? landmark.text.trim(),
                  'floor': chosen?.floor ?? floor.text.trim(),
                  'apartment': chosen?.apartment ?? apartment.text.trim(),
                  if (chosen != null) 'address_id': '${chosen!.id}',
                  if (chosen == null && addresses.items.isNotEmpty) 'save_address': 'true',
                  if (chosen == null && makeDefault) 'make_default': 'true',
                  if (when.text.trim().isNotEmpty) 'preferred_time': when.text.trim(),
                  'symptoms': symptoms.text.trim(),
                  'notes': notes.text.trim(),
                  if (chosen == null && lat != null && lng != null) 'lat': lat!.toStringAsFixed(7),
                  if (chosen == null && lat != null && lng != null) 'lng': lng!.toStringAsFixed(7),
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
            // The server saves a new address (the first one automatically); mock mode does the same locally.
            if (_signedIn) {
              if (!useRealApi && chosen == null) {
                await addresses.save(
                  SavedAddress(id: 0, address: address.text.trim(), landmark: landmark.text.trim(), floor: floor.text.trim(),
                      apartment: apartment.text.trim(), lat: lat, lng: lng),
                  makeDefault: makeDefault,
                );
              } else if (!useRealApi && makeDefault && chosen != null) {
                await addresses.setDefault(chosen!);
              } else if (useRealApi) {
                try { await addresses.load(); } catch (_) {}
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
  static const _page = 20;
  final _scroll = ScrollController();
  final _items = <ServiceRequest>[];
  Object? _error;
  bool _first = true, _busy = false, _more = true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 400) _next();
    });
    _next();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Loads the next 20 requests (called at the start and when the list is nearly at its end).
  Future<void> _next() async {
    if (_busy || !_more) return;
    setState(() => _busy = true);
    try {
      final page = await widget.repo.myRequests(offset: _items.length, limit: _page);
      if (!mounted) return;
      final known = _items.map((r) => r.id).toSet();
      setState(() {
        _items.addAll(page.where((r) => !known.contains(r.id)));
        _more = page.length == _page;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() { _busy = false; _first = false; });
    }
  }

  /// Fresh first page (pull to refresh, or coming back from a request). Keeps the list on screen while it loads.
  Future<void> _reload() async {
    try {
      final page = await widget.repo.myRequests(offset: 0, limit: _page);
      if (!mounted) return;
      setState(() {
        _items..clear()..addAll(page);
        _more = page.length == _page;
        _error = null;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    if (_error != null && _items.isEmpty) {
      final e = _error;
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(e is ApiException ? e.message : '$e', textAlign: TextAlign.center)));
    }
    if (_first) return const SkeletonList(itemHeight: 76);
    if (_items.isEmpty) return Center(child: Text(i18n.t('empty_requests')));
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _items.length + (_more ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          if (i == _items.length) {
            return _error != null
                ? OutlinedButton(onPressed: _next, child: Text(ar ? 'حاول تاني' : 'Try again'))
                : const Shimmer(child: SkeletonBox(height: 76, radius: 18));
          }
          final r = _items[i];
          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              title: Text(ar ? r.serviceNameAr : r.serviceNameEn, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${r.patientName} · ${r.createdLabel}'),
              trailing: Chip(
                label: Text(statusLabel(r.status), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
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
      ),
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

  /// Cancelling is only offered while the request is still waiting for approval.
  Widget _cancelButton(BuildContext context, bool ar) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: OutlinedButton.icon(
          key: const ValueKey('cancelRequestButton'),
          onPressed: () => _cancel(context),
          icon: const Icon(Icons.close_rounded),
          label: Text(ar ? 'إلغاء الطلب' : 'Cancel request'),
        ),
      );

  Future<void> _cancel(BuildContext context) async {
    final ar = i18n.isAr;
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(ar ? 'تلغي الطلب؟' : 'Cancel the request?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(ar ? 'الطلب لسه مستني موافقة الإدارة، فتقدر تلغيه من هنا.' : 'The request is still waiting for approval, so you can cancel it here.',
              style: const TextStyle(fontSize: 13, height: 1.6)),
          const SizedBox(height: 10),
          TextField(
            controller: reason,
            decoration: InputDecoration(labelText: ar ? 'السبب (اختياري)' : 'Reason (optional)'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(ar ? 'رجوع' : 'Back')),
          ElevatedButton(
              key: const ValueKey('confirmCancelRequest'),
              onPressed: () => Navigator.pop(c, true),
              child: Text(ar ? 'إلغاء الطلب' : 'Cancel request')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await appRepo.cancelRequest(request.id, reason.text.trim());
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    if (context.mounted) Navigator.pop(context);
  }

  Widget _contactCard(BuildContext context, bool ar) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: ListTile(
          leading: const Icon(Icons.support_agent, color: Brand.medicalBlue),
          title: Text(ar ? 'محتاج مساعدة في الطلب؟' : 'Need help with this request?'),
          subtitle: Text(Brand.businessPhoneDisplay, textDirection: TextDirection.ltr),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            WhatsAppButton(phone: Brand.businessPhone, text: '${ar ? 'استفسار عن الطلب' : 'About request'} ${request.id}'),
            CallButton(phone: Brand.businessPhone),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final quoted = request.status == RequestStatus.quoted;
    return Scaffold(
      appBar: TAppBar(title: Text(ar ? request.serviceNameAr : request.serviceNameEn)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        OrderTracker(request: request),
        const SizedBox(height: 12),
        if (request.stage == 'new') _cancelButton(context, ar),
        _contactCard(context, ar),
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
                if (request.patientGender.isNotEmpty) (ar ? 'نوع المريض' : 'Patient gender', careGenderLabel(request.patientGender, ar)),
                if (request.caregiverGender.isNotEmpty) (ar ? 'مقدم الرعاية' : 'Caregiver', careGenderLabel(request.caregiverGender, ar)),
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
        ListTile(
            leading: const Icon(Icons.chat, color: Color(0xFF25D366)),
            title: Text(Brand.businessPhoneDisplay, textDirection: TextDirection.ltr),
            subtitle: Text(i18n.t('whatsapp')),
            trailing: const Icon(Icons.arrow_back_ios_new, size: 14),
            onTap: () => openWa(context, Brand.businessPhone)),
        ListTile(
            leading: Icon(Icons.phone, color: Brand.accent(context)),
            title: Text(Brand.businessPhoneDisplay, textDirection: TextDirection.ltr),
            subtitle: Text(i18n.t('call')),
            trailing: const Icon(Icons.arrow_back_ios_new, size: 14),
            onTap: () => openTel(context, Brand.businessPhone)),
        ListTile(leading: Icon(Icons.phone, color: Brand.accent(context)), title: Text(Brand.phonePrimary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('call')), onTap: () => openTel(context, Brand.phonePrimary)),
        ListTile(leading: Icon(Icons.phone, color: Brand.accent(context)), title: Text(Brand.phoneSecondary, textDirection: TextDirection.ltr), subtitle: Text(i18n.t('call')), onTap: () => openTel(context, Brand.phoneSecondary)),
        ListTile(leading: const Icon(Icons.location_on, color: Brand.heartRed), title: Text(ar ? Brand.addressAr : Brand.addressEn), subtitle: Text(ar ? Brand.coverageAr : Brand.coverageEn)),
      ]),
    );
  }
}


/// Order stages for the customer: new, confirmed, on the way, done. What is finished is blue, what is left is grey.
/// A cancelled / declined order shows a red notice instead, and a done order shows its refund state.
class OrderTracker extends StatelessWidget {
  final ServiceRequest request;
  const OrderTracker({super.key, required this.request});

  String get _stage {
    if (request.stage.isNotEmpty) return request.stage;
    return switch (request.status) {
      RequestStatus.review => 'new',
      RequestStatus.quoted => 'quoted',
      RequestStatus.accepted => 'confirmed',
      RequestStatus.done => 'done',
      RequestStatus.declined => 'declined',
    };
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final st = _stage;
    final steps = ar ? ['جديد', 'مؤكد', 'في الطريق', 'تم'] : ['New', 'Confirmed', 'On the way', 'Done'];
    final idx = switch (st) { 'new' || 'quoted' => 0, 'confirmed' => 1, 'on_way' => 2, 'done' => 3, _ => -1 };
    final closed = idx < 0;
    final accent = Brand.accent(context);
    final grey = Brand.subtext(context).withValues(alpha: .45);
    final note = switch (st) {
      'new' => ar ? 'استلمنا طلبك وبنراجعه' : 'We received your order and are reviewing it',
      'quoted' => ar ? 'وصلك عرض سعر. محتاجين ردك' : 'You have a price offer. Please reply',
      'confirmed' => ar ? 'تم تأكيد الطلب وميعاد الزيارة' : 'Order and visit time confirmed',
      'on_way' => ar ? 'الممرض في الطريق ليك' : 'The nurse is on the way',
      'done' => ar ? 'تم إنهاء الطلب' : 'The order is done',
      'declined' => ar ? 'تم رفض العرض. الطلب اتقفل' : 'You declined the offer. The order is closed',
      _ => ar ? 'تم إلغاء الطلب' : 'The order was cancelled',
    };
    Widget dot(int i) {
      final reached = !closed && i <= idx;
      return Container(
        width: 26, height: 26,
        decoration: BoxDecoration(shape: BoxShape.circle, color: reached ? (st == 'done' ? Colors.green : accent) : grey.withValues(alpha: .25),
            border: Border.all(color: reached ? Colors.transparent : grey, width: 1.5)),
        child: Icon(reached ? Icons.check : Icons.circle, size: reached ? 16 : 8, color: reached ? Colors.white : grey),
      );
    }

    return Card(
      key: const ValueKey('orderTracker'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
        child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < 4; i++) ...[
              Expanded(
                child: Column(children: [
                  Row(children: [
                    Expanded(child: i == 0 ? const SizedBox() : Container(height: 3, color: !closed && i <= idx ? accent : grey.withValues(alpha: .35))),
                    dot(i),
                    Expanded(child: i == 3 ? const SizedBox() : Container(height: 3, color: !closed && i < idx ? accent : grey.withValues(alpha: .35))),
                  ]),
                  const SizedBox(height: 6),
                  Text(steps[i], textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, fontWeight: !closed && i == idx ? FontWeight.w900 : FontWeight.w600,
                          color: !closed && i <= idx ? null : Brand.subtext(context))),
                ]),
              ),
            ],
          ]),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: (closed ? Brand.heartRed : accent).withValues(alpha: .12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(note, key: const ValueKey('trackerNote'), style: TextStyle(fontWeight: FontWeight.w800, color: closed ? Brand.heartRed : null)),
              if (st == 'cancelled' && request.cancelReason.isNotEmpty)
                Text('${ar ? 'السبب' : 'Reason'}: ${request.cancelReason}', style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
              if (st == 'done' && request.refundState == 'requested')
                Text(ar ? 'طلب المرتجع قيد المراجعة' : 'Your return request is being reviewed', style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
              if (st == 'done' && request.refundState == 'refunded')
                Text(ar ? 'تم رد المبلغ' : 'The money was returned', style: const TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
      ),
    );
  }
}
