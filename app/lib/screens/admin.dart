import 'home_button.dart';
import 'visit_picker.dart';
import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../i18n.dart';
import '../session.dart';
import 'avatar.dart';
import '../config/api_config.dart';
import '../data/admin_sync.dart';
import '../data/contact.dart';
import '../data/api_client.dart';
import 'admin_customers.dart';
import 'location_map.dart';
import 'admin_services.dart';
import '../data/staff.dart';
import '../data/attachments.dart';
import '../widgets/attachment_thumb.dart';
import '../widgets/skeleton.dart';
import 'admin_users.dart';

/// Admin / dispatcher designs. Design preview only: mock data, no backend,
/// nothing is saved, sign-in accepts anything.
enum Stage { fresh, confirmed, onWay, done }

enum RefundState { none, requested, refunded }

String refundLabel(RefundState r, bool ar) => switch (r) {
      RefundState.none => '',
      RefundState.requested => ar ? 'مطلوب' : 'Requested',
      RefundState.refunded => ar ? 'تم رد المبلغ' : 'Money returned',
    };

String stageLabel(Stage s, bool ar) => switch (s) {
      Stage.fresh => ar ? 'جديد' : 'New',
      Stage.confirmed => ar ? 'مؤكد' : 'Confirmed',
      Stage.onWay => ar ? 'في الطريق' : 'On the way',
      Stage.done => ar ? 'تم' : 'Done',
    };

Color stageColor(Stage s) => switch (s) {
      Stage.fresh => Colors.orange,
      Stage.confirmed => Brand.medicalBlue,
      Stage.onWay => Colors.green,
      Stage.done => const Color(0xFF5C6BC0),
    };

class AdminOrder {
  final String id, serviceAr, serviceEn, patient, phone, areaAr, areaEn, whenAr, whenEn, noteAr, noteEn;
  Stage stage;
  double? price;
  bool paidOnline, cancelled;
  RefundState refund;
  double? refundAmount;
  String? refundReason;
  AdminOrder(this.id, this.serviceAr, this.serviceEn, this.patient, this.phone, this.areaAr, this.areaEn,
      this.whenAr, this.whenEn, this.noteAr, this.noteEn, this.stage,
      [this.price, this.paidOnline = false, this.cancelled = false, this.refund = RefundState.none,
      this.refundAmount, this.refundReason]);
  String? cancelReason;
  /// 'staff' or 'customer': who cancelled the request.
  String cancelledBy = '';
  String? mapAddress, mapAddressSource; // address looked up from the pin (real data)
  double? defaultPrice; // the service's default price, prefilled when the order has none
  String floor = '', apartment = '';
  String visitTime = ''; // confirmed visit time (what the customer sees); whenAr/whenEn is the requested time
  double? lat, lng; // saved location (real data, or demo)
  List<AttachmentInfo> files = [];
  String created = ''; // date placed (real data only)
  bool get refundable => stage == Stage.done && !cancelled;
}

final List<AdminOrder> mockOrders = [
  AdminOrder('A-1042', 'الحقن والمحاليل', 'Injections and IV fluids', 'الحاج محمود', '01000000001', 'الزيتون', 'El-Zeitoun',
      'اليوم ٦ مساءً', 'Today 6 PM', 'حقنة عضلي كل ٨ ساعات بروشتة من الطبيب', 'Intramuscular injection every 8 hours, doctor prescription', Stage.fresh)
    ..floor = '٣'
    ..apartment = '١٢'
    ..defaultPrice = 200
    ..mapAddress = 'شارع الحرية، المنطقة السادسة، مدينة نصر، القاهرة'
    ..mapAddressSource = 'osm'
    ..lat = 30.0444
    ..lng = 31.2357
    ..files = [AttachmentInfo(1, 'prescription.jpg', 'image/jpeg', 312000), AttachmentInfo(2, 'tests.pdf', 'application/pdf', 845000)],
  AdminOrder('A-1041', 'الجروح والغرز', 'Wounds and stitches', 'الحاجة كريمة', '01000000002', 'المطرية', 'El-Matareya',
      'بكرة ١٠ صباحًا', 'Tomorrow 10 AM', 'غيار على جرح بعد عملية', 'Dressing after surgery', Stage.fresh),
  AdminOrder('A-1040', 'طبيب ممارس عام', 'General practitioner', 'أحمد علي', '01000000003', 'مدينة نصر', 'Nasr City',
      'اليوم ٨ مساءً', 'Today 8 PM', 'ارتفاع حرارة من يومين', 'Fever for two days', Stage.confirmed, 400, true),
  AdminOrder('A-1039', 'رسم قلب منزلي', 'Home ECG', 'الحاج سيد', '01000000004', 'الزيتون', 'El-Zeitoun',
      'اليوم ٤ عصرًا', 'Today 4 PM', 'ألم خفيف في الصدر', 'Mild chest discomfort', Stage.onWay, 350),
  AdminOrder('A-1038', 'رعاية المرضى وكبار السن', 'Patient and elderly care', 'الحاجة نفيسة', '01000000005', 'عين شمس', 'Ain Shams',
      'أمس ٩ صباحًا', 'Yesterday 9 AM', 'رعاية يومية ٨ ساعات', 'Daily care, 8 hours', Stage.done, 1200, true, false, RefundState.refunded, 400, 'الخدمة غير مكتملة'),
  AdminOrder('A-1037', 'الجروح والغرز', 'Wounds and stitches', 'سامية محمد', '01000000006', 'الزيتون', 'El-Zeitoun',
      'أمس ٧ مساءً', 'Yesterday 7 PM', 'ألغى العميل قبل الزيارة', 'Customer cancelled before the visit', Stage.confirmed, 300, true, true)..cancelReason = 'العميل طلب الإلغاء',
  AdminOrder('A-1036', 'الحقن والمحاليل', 'Injections and IV fluids', 'عادل فتحي', '01000000007', 'المطرية', 'El-Matareya',
      'من ٣ أيام', '3 days ago', 'الخدمة لم تتم', 'Service did not take place', Stage.confirmed, 250, true, true)..cancelReason = 'لا يوجد ممرض متاح',
  AdminOrder('A-1043', 'تمريض الأطفال', 'Pediatric nursing', 'مريم أحمد', '01000000008', 'الزيتون', 'El-Zeitoun',
      'اليوم ١١ صباحًا', 'Today 11 AM', 'تنظيف أنف وتشفيط بلغم', 'Nasal cleaning and phlegm suction', Stage.done, 300),
  AdminOrder('A-1044', 'العلاج الطبيعي', 'Physiotherapy', 'الحاج إبراهيم', '01000000009', 'مدينة نصر', 'Nasr City',
      'اليوم ١٢ ظهرًا', 'Today 12 PM', 'جلسة تأهيل حركي', 'Mobility rehab session', Stage.done, 500, true, false, RefundState.requested, 500, 'العميل غير راضٍ عن الخدمة'),
  AdminOrder('A-1045', 'المعمل والتحاليل', 'Lab and tests', 'هدى سعيد', '01000000010', 'المطرية', 'El-Matareya',
      'اليوم ٩ صباحًا', 'Today 9 AM', 'سحب عينة تحاليل صائم', 'Fasting blood sample', Stage.done, 220),
  AdminOrder('A-1046', 'الجروح والغرز', 'Wounds and stitches', 'علي حسن', '01000000011', 'الزيتون', 'El-Zeitoun',
      'اليوم ٥ مساءً', 'Today 5 PM', 'فك غرز', 'Stitch removal', Stage.onWay, 250),
  AdminOrder('A-1047', 'رعاية المرضى وكبار السن', 'Patient and elderly care', 'الحاجة زينب', '01000000012', 'عين شمس', 'Ain Shams',
      'اليوم ٧ مساءً', 'Today 7 PM', 'مرافقة ليلية', 'Overnight companion', Stage.confirmed, 900, true),
  AdminOrder('A-1048', 'الحقن والمحاليل', 'Injections and IV fluids', 'سعاد عمر', '01000000013', 'الزيتون', 'El-Zeitoun',
      'اليوم ٨ مساءً', 'Today 8 PM', 'تركيب كانيولا ومحلول', 'Cannula and IV fluid', Stage.fresh),
  AdminOrder('A-1049', 'طبيب أخصائي أو استشاري', 'Specialist or consultant', 'ياسر منصور', '01000000014', 'مدينة نصر', 'Nasr City',
      'بكرة ٢ ظهرًا', 'Tomorrow 2 PM', 'باطنة عامة', 'General internal medicine', Stage.fresh),
];

Color _refundColor(RefundState r) => r == RefundState.refunded ? Colors.green : Colors.deepOrange;

Widget _chip(String text, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 12)),
    );

InputDecoration _dec(String label, IconData icon) => InputDecoration(labelText: label, prefixIcon: Icon(icon));

Widget adminOrderCard(BuildContext context, AdminOrder o, bool ar, String chipText, Color chipColor, VoidCallback refresh) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => AdminOrderScreen(order: o)));
          refresh();
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(ar ? o.serviceAr : o.serviceEn,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
              _chip(chipText, chipColor),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.person, size: 16, color: Brand.accent(context)), SizedBox(width: 6),
              Text(o.patient), const Spacer(),
              Text(o.id, style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.location_on, size: 16, color: Brand.heartRed), const SizedBox(width: 6),
              Text(ar ? o.areaAr : o.areaEn), const SizedBox(width: 14),
              const Icon(Icons.schedule, size: 16, color: Brand.medicalBlue), const SizedBox(width: 6),
              Text(ar ? o.whenAr : o.whenEn),
              const Spacer(),
              if (o.price != null)
                Text('${o.price!.toStringAsFixed(0)} ${ar ? 'ج.م' : 'EGP'}', style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ]),
        ),
      ),
    ),
  );
}

/// Filtered orders list opened from a statistic.
class AdminOrdersListScreen extends StatefulWidget {
  final String title;
  final bool Function(AdminOrder) test;
  const AdminOrdersListScreen({super.key, required this.title, required this.test});
  @override
  State<AdminOrdersListScreen> createState() => _AdminOrdersListScreenState();
}

class _AdminOrdersListScreenState extends State<AdminOrdersListScreen> {
  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final items = mockOrders.where(widget.test).toList();
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text('${widget.title} (${items.length})')),
      body: items.isEmpty
          ? Center(child: Text(ar ? 'لا توجد طلبات' : 'No orders', style: TextStyle(color: Brand.subtext(context))))
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (final o in items)
                adminOrderCard(context, o, ar,
                    o.cancelled ? (ar ? 'ملغي' : 'Cancelled') : stageLabel(o.stage, ar),
                    o.cancelled ? Colors.red : stageColor(o.stage), () => setState(() {})),
              if (adminOrdersHasMore) LoadMoreOrders(onLoaded: () => setState(() {})),
            ]),
    );
  }
}

/// "Load more" button at the end of an order list: fetches the next 20 orders.
class LoadMoreOrders extends StatefulWidget {
  final VoidCallback onLoaded;
  const LoadMoreOrders({super.key, required this.onLoaded});
  @override
  State<LoadMoreOrders> createState() => _LoadMoreOrdersState();
}

class _LoadMoreOrdersState extends State<LoadMoreOrders> {
  bool busy = false;

  Future<void> _go() async {
    setState(() => busy = true);
    try {
      await loadMoreAdminOrders();
      widget.onLoaded();
    } catch (e) {
      if (mounted) showApiError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (busy) return const Padding(padding: EdgeInsets.only(bottom: 12), child: SkeletonBox(height: 84, radius: 18));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OutlinedButton.icon(
        key: const ValueKey('loadMoreOrders'),
        onPressed: _go,
        icon: const Icon(Icons.expand_more),
        label: Text(i18n.isAr ? 'تحميل المزيد' : 'Load more'),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
      ),
    );
  }
}

class AdminDashboardScreen extends StatefulWidget {
  final int initialTab;
  final bool embedded; // inside the bottom tab: no back arrow
  const AdminDashboardScreen({super.key, this.initialTab = 0, this.embedded = false});
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final more = adminOrdersHasMore ? '+' : '';
    return DefaultTabController(
      initialIndex: widget.initialTab,
      length: Stage.values.length + 2,
      child: Scaffold(
        appBar: TAppBar(
          showHome: !widget.embedded,
          leading: widget.embedded ? null : const BackButton(),
          title: Text(ar ? (widget.embedded ? 'إدارة الطلبات' : 'لوحة الطلبات') : (widget.embedded ? 'Order management' : 'Orders board')),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final s in Stage.values)
                Tab(text: '${stageLabel(s, ar)} ${mockOrders.where((o) => !o.cancelled && o.stage == s).length}$more'),
              Tab(text: '${ar ? 'ملغي' : 'Cancelled'} ${mockOrders.where((o) => o.cancelled).length}$more'),
              Tab(text: '${ar ? 'مرتجع' : 'Returns'} ${mockOrders.where((o) => o.refund != RefundState.none).length}$more'),
            ],
          ),
        ),
        body: TabBarView(children: [
          for (final s in Stage.values) _list(context, s, ar),
          _list(context, null, ar, cancelledTab: true),
          _list(context, null, ar),
        ]),
      ),
    );
  }

  Widget _list(BuildContext context, Stage? s, bool ar, {bool cancelledTab = false}) {
    final items = cancelledTab
        ? mockOrders.where((o) => o.cancelled).toList()
        : s == null
        ? mockOrders.where((o) => o.refund != RefundState.none).toList()
        : mockOrders.where((o) => !o.cancelled && o.stage == s).toList();
    if (items.isEmpty && !adminOrdersHasMore) {
      return Center(child: Text(ar ? 'لا توجد طلبات هنا' : 'No orders here', style: TextStyle(color: Brand.subtext(context))));
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (final o in items)
        adminOrderCard(context, o, ar,
            cancelledTab ? (ar ? 'ملغي' : 'Cancelled') : s == null ? refundLabel(o.refund, ar) : stageLabel(o.stage, ar),
            cancelledTab ? Colors.red : s == null ? _refundColor(o.refund) : stageColor(o.stage),
            () => setState(() {})),
      if (adminOrdersHasMore) LoadMoreOrders(onLoaded: () => setState(() {})),
    ]);
  }
}

Future<String?> _cancelDialog(BuildContext context, bool ar) {
  final reasons = ar
      ? ['العميل طلب الإلغاء', 'لا يوجد ممرض متاح', 'خارج منطقة التغطية', 'طلب مكرر', 'أخرى']
      : ['Customer asked to cancel', 'No nurse available', 'Outside coverage area', 'Duplicate request', 'Other'];
  var sel = 0;
  return showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setD) => AlertDialog(
        title: Text(ar ? 'إلغاء الطلب' : 'Cancel order', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ar ? 'سبب الإلغاء' : 'Reason', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final e in reasons.asMap().entries)
              ChoiceChip(label: Text(e.value), selected: sel == e.key, onSelected: (_) => setD(() => sel = e.key)),
          ]),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(ar ? 'رجوع' : 'Back')),
          TextButton(onPressed: () => Navigator.pop(c, reasons[sel]), child: Text(ar ? 'تأكيد الإلغاء' : 'Confirm cancel')),
        ],
      ),
    ),
  );
}

Future<bool> _confirm(BuildContext context, String text, bool ar) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(text, style: const TextStyle(height: 1.6)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(ar ? 'رجوع' : 'Back')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(ar ? 'تأكيد' : 'Confirm')),
      ],
    ),
  );
  return r ?? false;
}

class AdminOrderScreen extends StatefulWidget {
  final AdminOrder order;
  const AdminOrderScreen({super.key, required this.order});
  @override
  State<AdminOrderScreen> createState() => _AdminOrderScreenState();
}

class _AdminOrderScreenState extends State<AdminOrderScreen> {
  late int pay = widget.order.paidOnline ? 1 : 0;
  bool fullRefund = true;
  bool geoLoading = false;
  String? geoError;

  @override
  void initState() {
    super.initState();
    final o = widget.order;
    if (useRealApi && o.lat != null && (o.mapAddress ?? '').isEmpty) _lookupAddress();
  }

  /// Asks the server to turn the pin into an address (stored on the request, so it is looked up once).
  /// After any action on the order: close this screen and land on Order Management.
  void _toOrders() {
    if (!mounted) return;
    shellTab.value = 1;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _lookupAddress() async {
    final o = widget.order;
    setState(() { geoLoading = true; geoError = null; });
    try {
      final r = await api.post('/api/admin/requests/${o.id}/map-address') as Map;
      o.mapAddress = r['map_address'] as String?;
      o.mapAddressSource = r['map_address_source'] as String?;
    } on ApiException catch (e) {
      geoError = e.message;
    } finally {
      if (mounted) setState(() => geoLoading = false);
    }
  }
  int reason = 0;
  final TextEditingController partial = TextEditingController();
  final FocusNode priceFocus = FocusNode();
  late final TextEditingController visit = TextEditingController(text: widget.order.visitTime.isNotEmpty ? widget.order.visitTime : widget.order.whenAr);
  late final TextEditingController price = TextEditingController(
      text: (widget.order.price ?? widget.order.defaultPrice)?.toStringAsFixed(0) ?? '');

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final o = widget.order;
    Widget section(String title, IconData icon, List<Widget> kids) => Card(
          margin: const EdgeInsets.only(bottom: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, color: Brand.accent(context), size: 20), SizedBox(width: 8),
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 12),
              ...kids,
            ]),
          ),
        );
    final next = switch (o.stage) {
      Stage.fresh => (ar ? 'تأكيد الطلب' : 'Confirm order', Stage.confirmed),
      Stage.confirmed => (ar ? 'الممرض في الطريق' : 'Mark on the way', Stage.onWay),
      Stage.onWay => (ar ? 'تم تنفيذ الخدمة' : 'Mark done', Stage.done),
      Stage.done => null,
    };
    final reasons = ar
        ? ['العميل غير راضٍ عن الخدمة', 'الخدمة غير مكتملة', 'خطأ في السعر', 'أخرى']
        : ['Customer not satisfied', 'Service incomplete', 'Wrong price', 'Other'];
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text('${ar ? 'طلب' : 'Order'} ${o.id}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        // status stepper
        Row(children: [
          for (final s in Stage.values) ...[
            Expanded(
              child: Column(children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: s.index <= o.stage.index ? stageColor(o.stage) : Brand.softBlue,
                  child: Icon(s.index <= o.stage.index ? Icons.check : Icons.circle, size: 14,
                      color: s.index <= o.stage.index ? Colors.white : Colors.grey),
                ),
                const SizedBox(height: 4),
                Text(stageLabel(s, ar), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              ]),
            ),
          ],
        ]),
        const SizedBox(height: 16),
        if (o.cancelled) Padding(padding: const EdgeInsets.only(bottom: 12), child: Align(alignment: AlignmentDirectional.centerStart, child: _chip(ar ? 'ملغي' : 'Cancelled', Colors.red))),
        section(ar ? 'الطلب' : 'Request', Icons.assignment, [
          Text(ar ? o.serviceAr : o.serviceEn, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(ar ? o.noteAr : o.noteEn, style: TextStyle(color: Brand.subtext(context), height: 1.6)),
          const SizedBox(height: 6),
          Text('${ar ? 'الموعد المطلوب' : 'Requested time'}: ${ar ? o.whenAr : o.whenEn}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          if (o.cancelled && o.paidOnline) ...[
            const SizedBox(height: 6),
            Text(ar ? 'تم رد المبلغ المدفوع أونلاين (${(o.price ?? 0).toStringAsFixed(0)} ج.م) مع الإلغاء' : 'The online payment (${(o.price ?? 0).toStringAsFixed(0)} EGP) is returned with the cancellation', style: TextStyle(color: Brand.subtext(context))),
          ],
          if (o.cancelled && o.cancelledBy == 'customer') ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: Brand.heartRed.withValues(alpha: .12), borderRadius: BorderRadius.circular(8)),
              child: Text(ar ? 'ألغى العميل الطلب' : 'Cancelled by the customer',
                  key: const ValueKey('cancelledByCustomerBadge'),
                  style: const TextStyle(color: Brand.heartRed, fontWeight: FontWeight.w800, fontSize: 12)),
            ),
          ],
          if (o.cancelled && o.cancelReason != null) ...[
            const SizedBox(height: 6),
            Text('${ar ? 'سبب الإلغاء' : 'Cancel reason'}: ${o.cancelReason}', style: const TextStyle(color: Brand.heartRed, fontWeight: FontWeight.w700)),
          ],
        ]),
        section(ar ? 'بيانات المريض' : 'Patient details', Icons.person, [
          TextFormField(initialValue: o.patient, decoration: _dec(ar ? 'الاسم' : 'Name', Icons.badge)),
          const SizedBox(height: 10),
          TextFormField(initialValue: o.phone, keyboardType: TextInputType.phone, textDirection: TextDirection.ltr,
              decoration: _dec(ar ? 'رقم الموبايل' : 'Phone', Icons.phone).copyWith(suffixIcon: WhatsAppButton(phone: o.phone))),
          const SizedBox(height: 10),
          TextFormField(decoration: _dec(ar ? 'السن' : 'Age', Icons.cake)),
          const SizedBox(height: 10),
          TextFormField(maxLines: 2, decoration: _dec(ar ? 'الحالة والملاحظات الطبية' : 'Condition and notes', Icons.note)),
        ]),
        section(ar ? 'ميعاد الزيارة' : 'Visit time', Icons.event, [
          Text('${ar ? 'الموعد المطلوب من العميل' : 'Requested by the customer'}: ${o.whenAr.isEmpty ? '—' : (ar ? o.whenAr : o.whenEn)}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          VisitTimeField(controller: visit, onChanged: () => setState(() {}),
              label: ar ? 'ميعاد الزيارة المؤكد (بيظهر للعميل)' : 'Confirmed visit time (shown to the customer)'),
          const SizedBox(height: 6),
          Text(o.visitTime.isEmpty
              ? (ar ? 'لسه متأكدش. العميل مش شايف ميعاد لحد ما تأكد.' : 'Not confirmed yet. The customer sees no visit time until you confirm.')
              : (ar ? 'الميعاد المؤكد: ${o.visitTime}' : 'Confirmed: ${o.visitTime}'),
              style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            if (o.whenAr.isNotEmpty && visit.text.trim() != o.whenAr)
              TextButton(onPressed: () => setState(() => visit.text = o.whenAr),
                  child: Text(ar ? 'أكّد الموعد المطلوب' : 'Confirm the requested time')),
            if (!o.cancelled && o.stage != Stage.done && o.stage != Stage.fresh && session.can(Perm.changeStatus) &&
                visit.text.trim().isNotEmpty && visit.text.trim() != o.visitTime)
              ElevatedButton(
                onPressed: () async {
                  final v = visit.text.trim();
                  if (useRealApi) {
                    try {
                      await apiSetVisitTime(o, v);
                    } catch (e) {
                      if (context.mounted) showApiError(context, e);
                      return;
                    }
                  }
                  setState(() => o.visitTime = v);
                  _toOrders();
                },
                child: Text(ar ? 'حفظ الميعاد' : 'Save time'),
              ),
          ]),
        ]),
        section(ar ? 'الدفع والسعر' : 'Payment and price', Icons.payments, [
          Wrap(spacing: 8, children: [
            for (final e in [(ar ? 'كاش عند الزيارة' : 'Cash at visit'), (ar ? 'أونلاين' : 'Online')].asMap().entries)
              ChoiceChip(label: Text(e.value), selected: pay == e.key, onSelected: (_) => setState(() => pay = e.key)),
          ]),
          const SizedBox(height: 12),
          TextField(controller: price, focusNode: priceFocus, keyboardType: TextInputType.number,
              decoration: _dec(ar ? 'السعر (ج.م)' : 'Price (EGP)', Icons.sell)),
          if (o.defaultPrice != null) ...[
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: Text(
                    ar ? 'السعر الافتراضي للخدمة: ${o.defaultPrice!.toStringAsFixed(0)} ج.م. لو غيّرته هنا بيتغير في الطلب ده بس.'
                        : 'Service default: ${o.defaultPrice!.toStringAsFixed(0)} EGP. Changing it here affects this order only.',
                    style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
              ),
              if (price.text != o.defaultPrice!.toStringAsFixed(0))
                TextButton(onPressed: () => setState(() => price.text = o.defaultPrice!.toStringAsFixed(0)),
                    child: Text(ar ? 'الافتراضي' : 'Use default')),
            ]),
          ] else if (o.price == null) ...[
            const SizedBox(height: 6),
            Text(ar ? 'لازم تحدد السعر قبل التأكيد. تقدر تحدد سعر افتراضي للخدمة من شاشة الخدمات والأسعار.'
                : 'Set a price before confirming. You can set a default price per service in Services and prices.',
                style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
          ],
          if (o.paidOnline) ...[
            const SizedBox(height: 10),
            _chip(ar ? 'مدفوع أونلاين' : 'Paid online', Colors.green),
          ],
        ]),
        section(ar ? 'الموقع' : 'Location', Icons.location_on, [
          if (o.lat != null) ...[
            LocationMap(lat: o.lat!, lng: o.lng!),
            const SizedBox(height: 6),
            Text('${o.lat!.toStringAsFixed(5)}, ${o.lng!.toStringAsFixed(5)}',
                textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12, color: Brand.subtext(context))),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Brand.accent(context).withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.pin_drop, size: 18, color: Brand.accent(context)), const SizedBox(width: 6),
                  Text(ar ? 'العنوان من الخريطة' : 'Address from the map', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const Spacer(),
                  if (geoLoading)
                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  else if (useRealApi)
                    IconButton(visualDensity: VisualDensity.compact, tooltip: ar ? 'تحديث' : 'Refresh', icon: const Icon(Icons.refresh, size: 20), onPressed: _lookupAddress),
                ]),
                const SizedBox(height: 6),
                if ((o.mapAddress ?? '').isNotEmpty)
                  SelectableText(o.mapAddress!, style: const TextStyle(fontSize: 15, height: 1.5, fontWeight: FontWeight.w600))
                else
                  Text(geoLoading ? (ar ? 'جاري تحويل الموقع لعنوان...' : 'Looking up the address...') : (geoError ?? (ar ? 'غير متاح' : 'Not available')),
                      style: TextStyle(color: Brand.subtext(context))),
                if ((o.mapAddress ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                        ar ? 'تقريبي، حسب بيانات ${o.mapAddressSource == 'google' ? 'Google' : 'OpenStreetMap'}. راجع الدبوس على الخريطة قبل التوصيل.'
                            : 'Approximate, from ${o.mapAddressSource == 'google' ? 'Google' : 'OpenStreetMap'} data. Check the pin on the map before delivery.',
                        style: TextStyle(fontSize: 11.5, color: Brand.subtext(context))),
                  ),
              ]),
            ),
          ] else
            Container(
              height: 70, width: double.infinity, alignment: Alignment.center,
              decoration: BoxDecoration(color: Brand.softBlue, borderRadius: BorderRadius.circular(14)),
              child: Text(ar ? 'لم يسجّل العميل موقعه' : 'No location saved', style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.primary)),
            ),
          const SizedBox(height: 10),
          TextFormField(initialValue: ar ? o.areaAr : o.areaEn, readOnly: true, decoration: _dec(ar ? 'العنوان' : 'Address', Icons.home)),
          if (o.floor.isNotEmpty || o.apartment.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextFormField(initialValue: o.floor, readOnly: true, decoration: _dec(ar ? 'الدور' : 'Floor', Icons.stairs))),
              const SizedBox(width: 10),
              Expanded(child: TextFormField(initialValue: o.apartment, readOnly: true, decoration: _dec(ar ? 'رقم الشقة' : 'Apartment', Icons.meeting_room))),
            ]),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: o.lat == null ? null : () => openInMaps(o.lat!, o.lng!),
            icon: const Icon(Icons.map),
            label: Text(ar ? 'فتح في الخرائط' : 'Open in maps'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          ),
        ]),
        section(ar ? 'الروشتة والمرفقات' : 'Prescription and files', Icons.attach_file, [
          if (o.files.isEmpty)
            Text(ar ? 'لا توجد مرفقات' : 'No attachments', style: TextStyle(color: Brand.subtext(context)))
          else
            for (final f in o.files)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: AttachmentThumb(orderRef: o.id, file: f),
                title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(sizeLabel(f.size)),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () async {
                  if (!useRealApi) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ar ? 'نسخة تجريبية: الملف غير متاح' : 'Demo build: file not available')));
                    return;
                  }
                  try {
                    await openAttachment(o.id, f);
                  } on ApiException catch (e) {
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                  }
                },
              ),
        ]),
        if (o.refundable && session.can(Perm.returns))
          section(ar ? 'مرتجع' : 'Return', Icons.currency_exchange, [
            if (o.refund == RefundState.none) ...[
              Wrap(spacing: 8, children: [
                ChoiceChip(label: Text(ar ? 'مرتجع كامل' : 'Full return'), selected: fullRefund, onSelected: (_) => setState(() => fullRefund = true)),
                ChoiceChip(label: Text(ar ? 'مرتجع جزئي' : 'Partial return'), selected: !fullRefund, onSelected: (_) => setState(() => fullRefund = false)),
              ]),
              const SizedBox(height: 10),
              if (!fullRefund)
                TextField(controller: partial, keyboardType: TextInputType.number,
                    decoration: _dec(ar ? 'مبلغ المرتجع (ج.م)' : 'Return amount (EGP)', Icons.money_off)),
              if (!fullRefund) const SizedBox(height: 10),
              Text(ar ? 'سبب المرتجع' : 'Return reason', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, children: [
                for (final e in reasons.asMap().entries)
                  ChoiceChip(label: Text(e.value), selected: reason == e.key, onSelected: (_) => setState(() => reason = e.key)),
              ]),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final amt = fullRefund ? (o.price ?? 0) : (double.tryParse(partial.text) ?? 0);
                  if (await _confirm(context, ar ? 'تسجيل مرتجع بقيمة ${amt.toStringAsFixed(0)} ج.م؟' : 'Register a return of ${amt.toStringAsFixed(0)} EGP?', ar)) {
                    if (useRealApi) {
                      try {
                        await apiRefund(o, done: false, amount: amt, reason: reasons[reason]);
                      } catch (e) {
                        if (context.mounted) showApiError(context, e);
                        return;
                      }
                    }
                    setState(() { o.refund = RefundState.requested; o.refundAmount = amt; o.refundReason = reasons[reason]; });
                    _toOrders();
                  }
                },
                icon: const Icon(Icons.undo),
                label: Text(ar ? 'تسجيل مرتجع' : 'Register return'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.deepOrange, minimumSize: const Size.fromHeight(46)),
              ),
            ] else ...[
              Row(children: [
                _chip(refundLabel(o.refund, ar), _refundColor(o.refund)), const Spacer(),
                Text('${(o.refundAmount ?? 0).toStringAsFixed(0)} ${ar ? 'ج.م' : 'EGP'}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ]),
              const SizedBox(height: 8),
              Text('${ar ? 'السبب' : 'Reason'}: ${o.refundReason ?? ''}', style: TextStyle(color: Brand.subtext(context))),
              if (o.refund == RefundState.requested) ...[
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () async {
                    if (await _confirm(context, ar ? 'تأكيد أنه تم رد المبلغ للعميل؟' : 'Confirm the money was returned to the customer?', ar)) {
                      if (useRealApi) {
                        try {
                          await apiRefund(o, done: true, amount: o.refundAmount ?? 0, reason: o.refundReason ?? '');
                        } catch (e) {
                          if (context.mounted) showApiError(context, e);
                          return;
                        }
                      }
                      setState(() => o.refund = RefundState.refunded);
                      _toOrders();
                    }
                  },
                  child: Text(ar ? 'تأكيد رد المبلغ' : 'Confirm money returned'),
                ),
              ],
            ],
          ]),
        const SizedBox(height: 4),
        if (next != null && !o.cancelled && session.can(Perm.changeStatus))
          ElevatedButton(
            onPressed: () async {
              final p = double.tryParse(price.text.trim().replaceAll(',', '.'));
              if (next.$2 == Stage.confirmed && (p == null || p <= 0) && (o.price == null || o.price! <= 0)) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(ar ? 'حدد سعر الخدمة قبل تأكيد الطلب' : 'Set the price before confirming the order')));
                priceFocus.requestFocus();
                return;
              }
              final vt = visit.text.trim();
              if (next.$2 == Stage.confirmed && vt.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(ar ? 'حدد ميعاد الزيارة قبل تأكيد الطلب' : 'Set the visit time before confirming the order')));
                return;
              }
              if (useRealApi) {
                try {
                  await apiSetStage(o, next.$2, price: p, paidOnline: pay == 1, visitTime: next.$2 == Stage.confirmed ? vt : null);
                } catch (e) {
                  if (context.mounted) showApiError(context, e);
                  return;
                }
                if (p != null && p > 0) o.price = p;
                o.paidOnline = pay == 1;
              }
              if (next.$2 == Stage.confirmed) o.visitTime = vt;
              setState(() => o.stage = next.$2);
              _toOrders();
            },
            child: Text(next.$1),
          ),
        if (!o.cancelled && o.stage != Stage.done && session.can(Perm.cancel)) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final r = await _cancelDialog(context, ar);
              if (r != null && useRealApi) {
                try {
                  await apiCancel(o, r);
                } catch (e) {
                  if (context.mounted) showApiError(context, e);
                  return;
                }
              }
              if (r != null) {
                setState(() { o.cancelled = true; o.cancelReason = r; });
                _toOrders();
              }
            },
            icon: const Icon(Icons.cancel_outlined),
            style: OutlinedButton.styleFrom(foregroundColor: Brand.heartRed, minimumSize: const Size.fromHeight(48)),
            label: Text(ar ? 'إلغاء الطلب' : 'Cancel order'),
          ),
        ],
        if (session.can(Perm.delete)) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () async {
              if (await _confirm(context, ar ? 'حذف الطلب ${o.id} نهائيًا؟' : 'Delete order ${o.id} permanently?', ar)) {
                if (useRealApi) {
                  try {
                    await apiDeleteOrder(o);
                  } catch (e) {
                    if (context.mounted) showApiError(context, e);
                    return;
                  }
                }
                mockOrders.remove(o);
                _toOrders();
              }
            },
            icon: const Icon(Icons.delete_outline),
            style: TextButton.styleFrom(foregroundColor: Brand.heartRed),
            label: Text(ar ? 'حذف الطلب' : 'Delete order'),
          ),
        ],
        if (!session.can(Perm.changeStatus) && !session.can(Perm.cancel) && !session.can(Perm.returns) && !session.can(Perm.delete))
          Text(ar ? 'حسابك للمشاهدة فقط' : 'Your account is view-only', textAlign: TextAlign.center, style: TextStyle(color: Brand.subtext(context))),
        const SizedBox(height: 16),
      ]),
    );
  }
}


enum Range { day, week, month }

class AdminStatsScreen extends StatefulWidget {
  const AdminStatsScreen({super.key});
  @override
  State<AdminStatsScreen> createState() => _AdminStatsScreenState();
}

class _AdminStatsScreenState extends State<AdminStatsScreen> {
  Range range = Range.day;
  Map? ov; // real figures from the backend (real mode only)
  String? ovError;

  @override
  void initState() {
    super.initState();
    _loadOv();
  }

  Future<void> _loadOv() async {
    if (!useRealApi) return;
    try {
      final r = await api.get('/api/admin/stats/overview', {'range': range.name}) as Map;
      if (mounted) setState(() { ov = r; ovError = null; });
    } catch (e) {
      if (mounted) setState(() => ovError = e.toString());
    }
  }

  // The day figures are computed from the mock orders so drill-down matches.
  // Week and month are scaled mock figures (the list opened is the same sample).
  double get k => useRealApi ? 1 : switch (range) { Range.day => 1, Range.week => 6.2, Range.month => 26.5 };
  int n(num v) => (v * k).round();

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final live = mockOrders.where((o) => !o.cancelled).toList();
    final done = live.where((o) => o.stage == Stage.done).toList();
    final real = useRealApi && ov != null;
    int pick(String key, int fallback) => real ? ((ov![key] as num?) ?? 0).toInt() : fallback;
    final doneN = pick('done', done.length);
    final fresh = pick('new', live.where((o) => o.stage == Stage.fresh).length);
    final inProg = pick('in_progress', live.where((o) => o.stage == Stage.confirmed || o.stage == Stage.onWay).length);
    final cancelled = pick('cancelled', mockOrders.where((o) => o.cancelled).length);
    final refunds = pick('refunds', mockOrders.where((o) => o.refund != RefundState.none).length);
    final revenue = real ? ((ov!['revenue'] as num?) ?? 0).toDouble() : done.fold<double>(0, (a, o) => a + (o.price ?? 0));
    final avgResp = real
        ? (ov!['avg_response_minutes'] == null ? '—' : (ar ? '${(ov!['avg_response_minutes'] as num).round()} دقيقة' : '${(ov!['avg_response_minutes'] as num).round()} min'))
        : (ar ? '١٤ دقيقة' : '14 min');
    final cancelRate = real ? pick('cancel_rate_pct', 0) : (mockOrders.isEmpty ? 0 : (cancelled * 100 / mockOrders.length).round());
    final rangeLabel = switch (range) { Range.day => ar ? 'اليوم' : 'Today', Range.week => ar ? 'هذا الأسبوع' : 'This week', Range.month => ar ? 'هذا الشهر' : 'This month' };

    void open(String title, bool Function(AdminOrder) t) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => AdminOrdersListScreen(title: title, test: t)));

    Widget kpi(String label, String value, IconData icon, Color c, {VoidCallback? onTap}) => Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(radius: 16, backgroundColor: c.withValues(alpha: .15), child: Icon(icon, size: 18, color: Brand.lift(context, c))),
                  const Spacer(),
                  if (onTap != null) Icon(Icons.arrow_back_ios, size: 12, color: Brand.subtext(context)),
                ]),
                const SizedBox(height: 10),
                Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Brand.heading(context))),
                const SizedBox(height: 2),
                Text(label, style: TextStyle(fontSize: 12.5, color: Brand.subtext(context))),
              ]),
            ),
          ),
        );

    final List<int> bars = real
        ? [for (final b in (ov!['bars'] as List)) ((b as Map)['count'] as num).toInt()]
        : switch (range) {
            Range.day => [2, 3, 5, 4, 6, 4, 7, 5],
            Range.week => [32, 41, 38, 45, 50, 36, 28],
            Range.month => [160, 182, 171, 205],
          };
    final List<String> realLabels = real
        ? [
            for (var i = 0; i < (ov!['bars'] as List).length; i++)
              () {
                final d = DateTime.tryParse(((ov!['bars'] as List)[i] as Map)['start'] as String) ?? DateTime.now();
                const wk = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
                const wkAr = ['', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'];
                return switch (range) {
                  Range.day => '${d.hour}:00',
                  Range.week => ar ? wkAr[d.weekday] : wk[d.weekday],
                  Range.month => ar ? 'أسبوع ${i + 1}' : 'W${i + 1}',
                };
              }()
          ]
        : const [];
    final barLabels = real ? realLabels : switch (range) {
      Range.day => ['٩', '١٠', '١١', '١٢', '١', '٢', '٣', '٤'],
      Range.week => ar ? ['سبت', 'أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة'] : ['Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
      Range.month => ar ? ['أسبوع ١', 'أسبوع ٢', 'أسبوع ٣', 'أسبوع ٤'] : ['W1', 'W2', 'W3', 'W4'],
    };
    final maxBar = bars.fold<int>(1, (a, b) => a > b ? a : b);

    final services = <String, int>{};
    for (final o in mockOrders.where((o) => !o.cancelled)) { services[o.serviceAr] = (services[o.serviceAr] ?? 0) + 1; }
    final areas = <String, int>{};
    for (final o in mockOrders.where((o) => !o.cancelled)) { areas[o.areaAr] = (areas[o.areaAr] ?? 0) + 1; }

    Widget rankList(String title, IconData icon, Map<String, int> data, bool Function(AdminOrder, String) match) {
      final entries = data.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      if (entries.isEmpty) return const SizedBox.shrink();
      final top = entries.first.value;
      return Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Icon(icon, color: Brand.accent(context), size: 20), SizedBox(width: 8),
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))]),
            const SizedBox(height: 10),
            for (final e in entries)
              InkWell(
                onTap: () => open(e.key, (o) => !o.cancelled && match(o, e.key)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(ar ? e.key : mockOrders.firstWhere((o) => o.serviceAr == e.key || o.areaAr == e.key).labelEn(e.key), style: const TextStyle(fontSize: 13))),
                      Text('${n(e.value)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(value: e.value / top, minHeight: 8,
                          backgroundColor: Brand.medicalBlue.withValues(alpha: .18), color: Brand.medicalBlue),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      );
    }

    return Scaffold(
      appBar: TAppBar(
        leading: const BackButton(),
        title: Text(ar ? 'إحصائيات $rangeLabel' : 'Stats: $rangeLabel'),
        actions: const [Padding(padding: EdgeInsetsDirectional.only(end: 12), child: UserAvatar(role: Role.admin, radius: 17))],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SegmentedButton<Range>(
          segments: [
            ButtonSegment(value: Range.day, label: Text(ar ? 'يوم' : 'Day')),
            ButtonSegment(value: Range.week, label: Text(ar ? 'أسبوع' : 'Week')),
            ButtonSegment(value: Range.month, label: Text(ar ? 'شهر' : 'Month')),
          ],
          selected: {range},
          onSelectionChanged: (v) {
            setState(() { range = v.first; ov = null; });
            _loadOv();
          },
        ),
        if (ovError != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(ovError!, style: const TextStyle(color: Brand.heartRed, fontSize: 12))),
        if (!useRealApi && range != Range.day)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(ar ? 'أرقام تجريبية مجمّعة. القوائم تفتح بيانات اليوم التجريبية.' : 'Sample aggregated figures. Lists open the sample day data.',
                style: TextStyle(fontSize: 11.5, color: Brand.subtext(context))),
          ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.35,
          children: [
            kpi(ar ? 'طلبات مكتملة' : 'Completed', '${n(doneN)}', Icons.check_circle, Colors.green,
                onTap: () => open(ar ? 'طلبات مكتملة' : 'Completed', (o) => !o.cancelled && o.stage == Stage.done)),
            kpi(ar ? 'طلبات جديدة' : 'New', '${n(fresh)}', Icons.fiber_new, Colors.orange,
                onTap: () => open(ar ? 'طلبات جديدة' : 'New', (o) => !o.cancelled && o.stage == Stage.fresh)),
            kpi(ar ? 'قيد التنفيذ' : 'In progress', '${n(inProg)}', Icons.directions_walk, Brand.medicalBlue,
                onTap: () => open(ar ? 'قيد التنفيذ' : 'In progress', (o) => !o.cancelled && (o.stage == Stage.confirmed || o.stage == Stage.onWay))),
            kpi(ar ? 'ملغاة' : 'Cancelled', '${n(cancelled)}', Icons.cancel, Colors.red,
                onTap: () => open(ar ? 'ملغاة' : 'Cancelled', (o) => o.cancelled)),
            kpi(ar ? 'مرتجع' : 'Returns', '${n(refunds)}', Icons.assignment_return, Colors.deepOrange,
                onTap: () => open(ar ? 'مرتجع' : 'Returns', (o) => o.refund != RefundState.none)),
            kpi(ar ? 'إيراد ${range == Range.day ? 'اليوم' : ''}'.trim() : 'Revenue', '${n(revenue)} ${ar ? 'ج.م' : 'EGP'}', Icons.payments, Brand.primary,
                onTap: () => open(ar ? 'طلبات مكتملة' : 'Completed', (o) => !o.cancelled && o.stage == Stage.done)),
            kpi(ar ? 'متوسط زمن الرد' : 'Avg response time', avgResp, Icons.timer, Brand.medicalBlue),
            kpi(ar ? 'نسبة الإلغاء' : 'Cancel rate', '$cancelRate%', Icons.percent, Colors.grey),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Icon(Icons.bar_chart, color: Brand.accent(context), size: 20), SizedBox(width: 8),
                Text(ar ? 'الطلبات' : 'Orders', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))]),
              const SizedBox(height: 14),
              SizedBox(
                height: 140,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var i = 0; i < bars.length; i++)
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Text('${bars[i]}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Container(
                          height: 90 * bars[i] / maxBar, margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Brand.medicalBlue, Brand.primary]),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(barLabels[i], style: TextStyle(fontSize: 10, color: Brand.subtext(context))),
                      ]),
                    ),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        rankList(ar ? 'حسب الخدمة' : 'By service', Icons.medical_services, services, (o, key) => o.serviceAr == key),
        const SizedBox(height: 14),
        rankList(ar ? 'حسب المنطقة' : 'By area', Icons.map, areas, (o, key) => o.areaAr == key),
        const SizedBox(height: 16),
        if (session.can(Perm.orders))
          ElevatedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboardScreen())),
            icon: const Icon(Icons.list_alt),
            label: Text(ar ? 'لوحة الطلبات' : 'Orders board'),
          ),
        if (session.can(Perm.customers)) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomersDashboardScreen())),
            icon: const Icon(Icons.groups),
            label: Text(ar ? 'العملاء' : 'Customers'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
        if (session.can(Perm.services)) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ServicePricesScreen())),
            icon: const Icon(Icons.sell),
            label: Text(ar ? 'الخدمات والأسعار' : 'Services and prices'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
        if (session.can(Perm.users)) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StaffUsersScreen())),
            icon: const Icon(Icons.manage_accounts),
            label: Text(ar ? 'إدارة المستخدمين والصلاحيات' : 'Users and permissions'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
        const SizedBox(height: 12),
      ]),
    );
  }
}

extension on AdminOrder {
  String labelEn(String key) => serviceAr == key ? serviceEn : areaEn;
}
