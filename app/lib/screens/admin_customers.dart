import 'home_button.dart';
import 'package:flutter/material.dart';
import '../widgets/skeleton.dart';
import '../config/brand.dart';
import '../data/api_client.dart';
import '../data/customers.dart';
import '../data/contact.dart';
import '../i18n.dart';
import 'admin.dart';

String _egp(double v, bool ar) => '${v.toStringAsFixed(0)} ${ar ? 'ج.م' : 'EGP'}';

String _date(DateTime? d) => d == null ? '—' : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Widget _error(Object? e) =>
    Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(e is ApiException ? e.message : '$e', textAlign: TextAlign.center)));

// ------------------------------------------------------------------ dashboard
class CustomersDashboardScreen extends StatefulWidget {
  const CustomersDashboardScreen({super.key});
  @override
  State<CustomersDashboardScreen> createState() => _CustomersDashboardScreenState();
}

class _CustomersDashboardScreenState extends State<CustomersDashboardScreen> {
  final Future<List<CustomerInfo>> _f = loadCustomers();

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(ar ? 'العملاء' : 'Customers')),
      body: FutureBuilder<List<CustomerInfo>>(
        future: _f,
        builder: (context, snap) {
          if (snap.hasError) return _error(snap.error);
          if (!snap.hasData) return const SkeletonList();
          final all = snap.data!;
          final now = DateTime.now();
          bool within(DateTime? d, int days) => d != null && now.difference(d).inDays < days;
          final newWeek = all.where((c) => within(c.createdAt, 7)).toList();
          final active = all.where((c) => within(c.lastOrderAt, 30)).toList();
          final never = all.where((c) => c.orders == 0).toList();
          final top = [...all]..sort((a, b) => b.spent.compareTo(a.spent));

          void open(String title, bool Function(CustomerInfo) test, [CustomerSort sort = CustomerSort.recent]) => Navigator.push(
              context, MaterialPageRoute(builder: (_) => CustomersListScreen(title: title, test: test, initialSort: sort)));

          Widget kpi(String label, int value, IconData icon, Color c, VoidCallback onTap) => Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      CircleAvatar(radius: 16, backgroundColor: c.withValues(alpha: .15), child: Icon(icon, size: 18, color: Brand.lift(context, c))),
                      const SizedBox(height: 10),
                      Text('$value', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Brand.heading(context))),
                      const SizedBox(height: 2),
                      Text(label, style: TextStyle(fontSize: 12.5, color: Brand.subtext(context))),
                    ]),
                  ),
                ),
              );

          Widget segments(String title, IconData icon, List<(String, bool Function(CustomerInfo), CustomerSort)> rows) => Card(
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(icon, color: Brand.accent(context), size: 20), SizedBox(width: 8),
                      Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 8),
                    for (final r in rows)
                      InkWell(
                        onTap: () => open(r.$1, r.$2, r.$3),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: Row(children: [
                            Expanded(child: Text(r.$1)),
                            Text('${all.where(r.$2).length}', style: const TextStyle(fontWeight: FontWeight.w800)),
                            const SizedBox(width: 6),
                            Icon(Icons.arrow_back_ios, size: 12, color: Brand.subtext(context)),
                          ]),
                        ),
                      ),
                  ]),
                ),
              );

          return ListView(padding: const EdgeInsets.all(16), children: [
            GridView.count(
              crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.25,
              children: [
                kpi(ar ? 'إجمالي العملاء' : 'Total customers', all.length, Icons.groups, Brand.primary, () => open(ar ? 'كل العملاء' : 'All customers', (_) => true)),
                kpi(ar ? 'جدد آخر ٧ أيام' : 'New, last 7 days', newWeek.length, Icons.person_add, Colors.green, () => open(ar ? 'جدد آخر ٧ أيام' : 'New, last 7 days', (c) => within(c.createdAt, 7))),
                kpi(ar ? 'نشطين آخر ٣٠ يوم' : 'Active, last 30 days', active.length, Icons.bolt, Brand.medicalBlue, () => open(ar ? 'نشطين آخر ٣٠ يوم' : 'Active, last 30 days', (c) => within(c.lastOrderAt, 30))),
                kpi(ar ? 'لسه ما طلبوش' : 'Never ordered', never.length, Icons.hourglass_empty, Colors.orange, () => open(ar ? 'لسه ما طلبوش' : 'Never ordered', (c) => c.orders == 0)),
              ],
            ),
            const SizedBox(height: 14),
            segments(ar ? 'حسب عدد الطلبات' : 'By number of orders', Icons.receipt_long, [
              (ar ? 'بدون طلبات' : 'No orders', (c) => c.orders == 0, CustomerSort.recent),
              (ar ? 'طلب واحد' : '1 order', (c) => c.orders == 1, CustomerSort.recent),
              (ar ? '٢ إلى ٤ طلبات' : '2 to 4 orders', (c) => c.orders >= 2 && c.orders <= 4, CustomerSort.orders),
              (ar ? '٥ طلبات أو أكتر' : '5+ orders', (c) => c.orders >= 5, CustomerSort.orders),
            ]),
            const SizedBox(height: 14),
            segments(ar ? 'حسب إجمالي الإنفاق' : 'By total spend', Icons.payments, [
              (ar ? 'لم ينفق' : 'No spend', (c) => c.spent <= 0, CustomerSort.recent),
              (ar ? 'أقل من ١٠٠٠ ج.م' : 'Under 1,000 EGP', (c) => c.spent > 0 && c.spent < 1000, CustomerSort.spend),
              (ar ? '١٠٠٠ إلى ٤٩٩٩ ج.م' : '1,000 to 4,999 EGP', (c) => c.spent >= 1000 && c.spent < 5000, CustomerSort.spend),
              (ar ? '٥٠٠٠ ج.م أو أكتر' : '5,000 EGP or more', (c) => c.spent >= 5000, CustomerSort.spend),
            ]),
            const SizedBox(height: 14),
            Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.emoji_events, color: Brand.accent(context), size: 20), SizedBox(width: 8),
                    Text(ar ? 'أعلى العملاء إنفاقًا' : 'Top spenders', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 6),
                  if (top.where((c) => c.spent > 0).isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(ar ? 'لا توجد بيانات بعد' : 'No data yet', style: TextStyle(color: Brand.subtext(context)))),
                  for (final c in top.where((c) => c.spent > 0).take(5))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${c.orders} ${ar ? 'طلب' : 'orders'}'),
                      trailing: Text(_egp(c.spent, ar), style: const TextStyle(fontWeight: FontWeight.w800)),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerDetailScreen(customer: c))),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => open(ar ? 'كل العملاء' : 'All customers', (_) => true),
              icon: const Icon(Icons.list_alt),
              label: Text(ar ? 'قائمة العملاء' : 'Customers list'),
            ),
          ]);
        },
      ),
    );
  }
}

// ----------------------------------------------------------------------- list
enum CustomerSort { recent, orders, spend }

class CustomersListScreen extends StatefulWidget {
  final String title;
  final bool Function(CustomerInfo) test;
  final CustomerSort initialSort;
  const CustomersListScreen({super.key, required this.title, required this.test, this.initialSort = CustomerSort.recent});
  @override
  State<CustomersListScreen> createState() => _CustomersListScreenState();
}

class _CustomersListScreenState extends State<CustomersListScreen> {
  final Future<List<CustomerInfo>> _f = loadCustomers();
  final search = TextEditingController();
  late CustomerSort sort = widget.initialSort;

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(widget.title)),
      body: FutureBuilder<List<CustomerInfo>>(
        future: _f,
        builder: (context, snap) {
          if (snap.hasError) return _error(snap.error);
          if (!snap.hasData) return const SkeletonList();
          final q = search.text.trim().toLowerCase();
          final items = snap.data!
              .where(widget.test)
              .where((c) => q.isEmpty || c.name.toLowerCase().contains(q) || c.phone.contains(q))
              .toList()
            ..sort((a, b) => switch (sort) {
                  CustomerSort.recent => b.createdAt.compareTo(a.createdAt),
                  CustomerSort.orders => b.orders.compareTo(a.orders),
                  CustomerSort.spend => b.spent.compareTo(a.spent),
                });
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: ar ? 'بحث بالاسم أو الرقم' : 'Search by name or phone'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, children: [
                for (final e in [
                  (CustomerSort.recent, ar ? 'الأحدث' : 'Newest'),
                  (CustomerSort.orders, ar ? 'الأكتر طلبات' : 'Most orders'),
                  (CustomerSort.spend, ar ? 'الأعلى إنفاقًا' : 'Top spend'),
                ])
                  ChoiceChip(label: Text(e.$2), selected: sort == e.$1, onSelected: (_) => setState(() => sort = e.$1)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Align(alignment: AlignmentDirectional.centerStart, child: Text('${items.length} ${ar ? 'عميل' : 'customers'}', style: TextStyle(color: Brand.subtext(context), fontSize: 12))),
            ),
            Expanded(
              child: items.isEmpty
                  ? Center(child: Text(ar ? 'لا يوجد عملاء' : 'No customers', style: TextStyle(color: Brand.subtext(context))))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final c = items[i];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          child: ListTile(
                            leading: CircleAvatar(backgroundColor: Brand.softBlue, child: Text(c.name.isEmpty ? '?' : c.name.characters.first, style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.primary))),
                            title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: Directionality(textDirection: TextDirection.ltr, child: Align(alignment: AlignmentDirectional.centerStart, child: Text('${c.phone}   ·   ${c.orders} ${ar ? 'طلب' : 'orders'}'))),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              WhatsAppButton(phone: c.phone),
                              Text(_egp(c.spent, ar), style: const TextStyle(fontWeight: FontWeight.w800)),
                            ]),
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerDetailScreen(customer: c))),
                          ),
                        );
                      },
                    ),
            ),
          ]);
        },
      ),
    );
  }
}

// --------------------------------------------------------------------- detail
class CustomerDetailScreen extends StatelessWidget {
  final CustomerInfo customer;
  const CustomerDetailScreen({super.key, required this.customer});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(customer.name)),
      body: FutureBuilder<CustomerInfo>(
        future: loadCustomerDetail(customer),
        builder: (context, snap) {
          if (snap.hasError) return _error(snap.error);
          if (!snap.hasData) return const SkeletonList();
          final c = snap.data!;
          Widget stat(String label, String value) => Expanded(
                child: Column(children: [
                  Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Brand.heading(context))),
                  const SizedBox(height: 2),
                  Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: Brand.subtext(context))),
                ]),
              );
          Widget info(IconData icon, String label, String value) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, size: 18, color: Brand.accent(context)), SizedBox(width: 8),
                  Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Expanded(child: Text(value.isEmpty ? '—' : value)),
                ]),
              );
          return ListView(padding: const EdgeInsets.all(16), children: [
            Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Row(children: [
                    CircleAvatar(radius: 26, backgroundColor: Brand.softBlue, child: Text(c.name.isEmpty ? '?' : c.name.characters.first, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Brand.primary))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                        Row(children: [
                          Directionality(textDirection: TextDirection.ltr, child: Text(c.phone, style: TextStyle(color: Brand.subtext(context), fontSize: 14))),
                          WhatsAppButton(phone: c.phone),
                          CallButton(phone: c.phone),
                        ]),
                      ]),
                    ),
                  ]),
                  const Divider(height: 28),
                  Row(children: [
                    stat(ar ? 'الطلبات' : 'Orders', '${c.orders}'),
                    stat(ar ? 'المكتملة' : 'Completed', '${c.done}'),
                    stat(ar ? 'إجمالي الإنفاق' : 'Total spent', _egp(c.spent, ar)),
                    stat(ar ? 'متوسط الطلب' : 'Avg order', _egp(c.average, ar)),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  info(Icons.home, ar ? 'العنوان' : 'Address', c.address ?? ''),
                  info(Icons.flag, ar ? 'علامة مميزة' : 'Landmark', c.landmark ?? ''),
                  info(Icons.location_on, ar ? 'اللوكيشن' : 'Location', c.hasLocation ? (ar ? 'محفوظ' : 'Saved') : ''),
                  info(Icons.event, ar ? 'انضم في' : 'Joined', _date(c.createdAt)),
                  info(Icons.history, ar ? 'آخر طلب' : 'Last order', _date(c.lastOrderAt)),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            Text(ar ? 'سجل الطلبات' : 'Order history', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Brand.heading(context))),
            const SizedBox(height: 10),
            if (c.history.isEmpty) Text(ar ? 'لا توجد طلبات' : 'No orders yet', style: TextStyle(color: Brand.subtext(context))),
            for (final o in c.history)
              adminOrderCard(context, o, ar, o.cancelled ? (ar ? 'ملغي' : 'Cancelled') : stageLabel(o.stage, ar),
                  o.cancelled ? Colors.red : stageColor(o.stage), () {}),
          ]);
        },
      ),
    );
  }
}
