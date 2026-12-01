import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../i18n.dart';

/// Admin / dispatcher designs. Design preview only: mock data, no backend,
/// nothing is saved, sign-in accepts anything.
enum Stage { fresh, confirmed, onWay, done }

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
      Stage.done => Brand.navy,
    };

class AdminOrder {
  final String id, serviceAr, serviceEn, patient, phone, areaAr, areaEn, whenAr, whenEn, noteAr, noteEn;
  Stage stage;
  double? price;
  AdminOrder(this.id, this.serviceAr, this.serviceEn, this.patient, this.phone, this.areaAr, this.areaEn,
      this.whenAr, this.whenEn, this.noteAr, this.noteEn, this.stage, [this.price]);
}

final List<AdminOrder> mockOrders = [
  AdminOrder('A-1042', 'الحقن والمحاليل', 'Injections and IV fluids', 'الحاج محمود', '01000000001', 'الزيتون', 'El-Zeitoun',
      'اليوم ٦ مساءً', 'Today 6 PM', 'حقنة عضلي كل ٨ ساعات بروشتة من الطبيب', 'Intramuscular injection every 8 hours, doctor prescription', Stage.fresh),
  AdminOrder('A-1041', 'الجروح والغرز', 'Wounds and stitches', 'الحاجة كريمة', '01000000002', 'المطرية', 'El-Matareya',
      'بكرة ١٠ صباحًا', 'Tomorrow 10 AM', 'غيار على جرح بعد عملية', 'Dressing after surgery', Stage.fresh),
  AdminOrder('A-1040', 'طبيب ممارس عام', 'General practitioner', 'أحمد علي', '01000000003', 'مدينة نصر', 'Nasr City',
      'اليوم ٨ مساءً', 'Today 8 PM', 'ارتفاع حرارة من يومين', 'Fever for two days', Stage.confirmed, 400),
  AdminOrder('A-1039', 'رسم قلب منزلي', 'Home ECG', 'الحاج سيد', '01000000004', 'الزيتون', 'El-Zeitoun',
      'اليوم ٤ عصرًا', 'Today 4 PM', 'ألم خفيف في الصدر', 'Mild chest discomfort', Stage.onWay, 350),
  AdminOrder('A-1038', 'رعاية المرضى وكبار السن', 'Patient and elderly care', 'الحاجة نفيسة', '01000000005', 'عين شمس', 'Ain Shams',
      'أمس ٩ صباحًا', 'Yesterday 9 AM', 'رعاية يومية ٨ ساعات', 'Daily care, 8 hours', Stage.done, 1200),
];

InputDecoration _dec(String label, IconData icon) => InputDecoration(labelText: label, prefixIcon: Icon(icon));

class AdminLoginScreen extends StatelessWidget {
  const AdminLoginScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: AppBar(leading: const BackButton()),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        Center(child: Image.asset(Brand.logoAsset, height: 90)),
        const SizedBox(height: 16),
        Center(child: Text(ar ? 'دخول فريق التشغيل' : 'Operations sign-in',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.heading(context)))),
        const SizedBox(height: 6),
        Center(child: Text(ar ? 'لوحة استقبال ومتابعة الطلبات' : 'Request intake and tracking board',
            style: TextStyle(color: Brand.subtext(context)))),
        const SizedBox(height: 28),
        TextField(decoration: _dec(ar ? 'اسم المستخدم' : 'Username', Icons.person)),
        const SizedBox(height: 12),
        TextField(obscureText: true, decoration: _dec(ar ? 'كلمة المرور' : 'Password', Icons.lock)),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: () => Navigator.pushReplacement(
              context, MaterialPageRoute(builder: (_) => const AdminDashboardScreen())),
          child: Text(ar ? 'دخول' : 'Sign in'),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Brand.softBlue, borderRadius: BorderRadius.circular(12)),
          child: Text(ar ? 'نسخة معاينة للتصميم: أي بيانات تدخل بتفتح اللوحة، ومفيش حاجة بتتسجل.' : 'Design preview: any input opens the board, nothing is saved.',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Brand.navy, height: 1.6)),
        ),
      ]),
    );
  }
}

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return DefaultTabController(
      length: Stage.values.length,
      child: Scaffold(
        appBar: AppBar(
          leading: const BackButton(),
          title: Text(ar ? 'لوحة الطلبات' : 'Orders board'),
          bottom: TabBar(
            isScrollable: false,
            tabs: [
              for (final s in Stage.values)
                Tab(text: '${stageLabel(s, ar)} ${mockOrders.where((o) => o.stage == s).length}'),
            ],
          ),
        ),
        body: TabBarView(children: [
          for (final s in Stage.values) _list(context, s, ar),
        ]),
      ),
    );
  }

  Widget _list(BuildContext context, Stage s, bool ar) {
    final items = mockOrders.where((o) => o.stage == s).toList();
    if (items.isEmpty) {
      return Center(child: Text(ar ? 'لا توجد طلبات هنا' : 'No orders here', style: TextStyle(color: Brand.subtext(context))));
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (final o in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: InkWell(
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => AdminOrderScreen(order: o)));
                setState(() {});
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(ar ? o.serviceAr : o.serviceEn,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: stageColor(o.stage).withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
                      child: Text(stageLabel(o.stage, ar),
                          style: TextStyle(color: stageColor(o.stage), fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    const Icon(Icons.person, size: 16, color: Brand.primary), const SizedBox(width: 6),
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
        ),
    ]);
  }
}

class AdminOrderScreen extends StatefulWidget {
  final AdminOrder order;
  const AdminOrderScreen({super.key, required this.order});
  @override
  State<AdminOrderScreen> createState() => _AdminOrderScreenState();
}

class _AdminOrderScreenState extends State<AdminOrderScreen> {
  int pay = 0;
  bool located = false;
  late final TextEditingController price =
      TextEditingController(text: widget.order.price?.toStringAsFixed(0) ?? '');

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
                Icon(icon, color: Brand.primary, size: 20), const SizedBox(width: 8),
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
    return Scaffold(
      appBar: AppBar(leading: const BackButton(), title: Text('${ar ? 'طلب' : 'Order'} ${o.id}')),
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
        section(ar ? 'الطلب' : 'Request', Icons.assignment, [
          Text(ar ? o.serviceAr : o.serviceEn, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(ar ? o.noteAr : o.noteEn, style: TextStyle(color: Brand.subtext(context), height: 1.6)),
          const SizedBox(height: 6),
          Text('${ar ? 'الموعد المطلوب' : 'Requested time'}: ${ar ? o.whenAr : o.whenEn}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        section(ar ? 'بيانات المريض' : 'Patient details', Icons.person, [
          TextFormField(initialValue: o.patient, decoration: _dec(ar ? 'الاسم' : 'Name', Icons.badge)),
          const SizedBox(height: 10),
          TextFormField(initialValue: o.phone, textDirection: TextDirection.ltr, decoration: _dec(ar ? 'رقم الموبايل' : 'Phone', Icons.phone)),
          const SizedBox(height: 10),
          TextFormField(decoration: _dec(ar ? 'السن' : 'Age', Icons.cake)),
          const SizedBox(height: 10),
          TextFormField(maxLines: 2, decoration: _dec(ar ? 'الحالة والملاحظات الطبية' : 'Condition and notes', Icons.note)),
        ]),
        section(ar ? 'الدفع والسعر' : 'Payment and price', Icons.payments, [
          Wrap(spacing: 8, children: [
            for (final e in [(ar ? 'كاش عند الزيارة' : 'Cash at visit'), (ar ? 'أونلاين' : 'Online')].asMap().entries)
              ChoiceChip(label: Text(e.value), selected: pay == e.key, onSelected: (_) => setState(() => pay = e.key)),
          ]),
          const SizedBox(height: 12),
          TextField(controller: price, keyboardType: TextInputType.number,
              decoration: _dec(ar ? 'السعر (ج.م)' : 'Price (EGP)', Icons.sell)),
        ]),
        section(ar ? 'الموقع' : 'Location', Icons.location_on, [
          Container(
            height: 120, width: double.infinity,
            decoration: BoxDecoration(color: Brand.softBlue, borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Brand.medicalBlue.withValues(alpha: .4))),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(located ? Icons.check_circle : Icons.location_on, color: located ? Colors.green : Brand.heartRed, size: 34),
              const SizedBox(height: 4),
              Text(located ? (ar ? 'تم تسجيل الموقع' : 'Location saved') : (ar ? 'الموقع على الخريطة' : 'Map location'),
                  style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.primary)),
            ]),
          ),
          const SizedBox(height: 10),
          TextFormField(initialValue: ar ? o.areaAr : o.areaEn, decoration: _dec(ar ? 'العنوان' : 'Address', Icons.home)),
          const SizedBox(height: 10),
          TextFormField(decoration: _dec(ar ? 'علامة مميزة' : 'Landmark', Icons.flag)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => setState(() => located = true),
            icon: const Icon(Icons.my_location),
            label: Text(ar ? 'تسجيل اللوكيشن' : 'Record location'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          ),
        ]),
        const SizedBox(height: 4),
        if (next != null)
          ElevatedButton(
            onPressed: () => setState(() => o.stage = next.$2),
            child: Text(next.$1),
          ),
        if (o.stage == Stage.fresh) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () {},
            style: OutlinedButton.styleFrom(foregroundColor: Brand.heartRed, minimumSize: const Size.fromHeight(48)),
            child: Text(ar ? 'رفض الطلب' : 'Decline'),
          ),
        ],
        const SizedBox(height: 16),
      ]),
    );
  }
}
