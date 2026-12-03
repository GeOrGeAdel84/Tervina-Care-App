import 'home_button.dart';
import 'package:flutter/material.dart';
import '../widgets/skeleton.dart';
import '../config/brand.dart';
import '../data/api_client.dart';
import '../data/service_prices.dart';
import '../i18n.dart';

/// Staff with the "services" permission: set the default price of each service.
class ServicePricesScreen extends StatefulWidget {
  const ServicePricesScreen({super.key});
  @override
  State<ServicePricesScreen> createState() => _ServicePricesScreenState();
}

class _ServicePricesScreenState extends State<ServicePricesScreen> {
  late Future<List<ServicePrice>> _f = loadServicePrices();

  Future<void> _edit(ServicePrice s) async {
    final ar = i18n.isAr;
    final c = TextEditingController(text: s.price?.toStringAsFixed(0) ?? '');
    String? err;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(ar ? s.nameAr : s.nameEn),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              controller: c, autofocus: true, keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: ar ? 'السعر الافتراضي (ج.م)' : 'Default price (EGP)', errorText: err, prefixIcon: const Icon(Icons.sell)),
            ),
            const SizedBox(height: 8),
            Text(ar ? 'بيظهر تلقائيًا في الطلب، وتقدر تغيّره في طلب معين من غير ما يتغير السعر الافتراضي.'
                : 'It is prefilled on orders. You can change it on one order without changing the default.',
                style: TextStyle(fontSize: 12, color: Brand.subtext(ctx))),
          ]),
          actions: [
            if (s.price != null)
              TextButton(
                onPressed: () async {
                  try {
                    await saveServicePrice(s, null);
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  } on ApiException catch (e) {
                    setD(() => err = e.message);
                  }
                },
                child: Text(ar ? 'مسح السعر' : 'Clear price'),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ar ? 'إلغاء' : 'Cancel')),
            FilledButton(
              onPressed: () async {
                final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
                if (v == null || v <= 0) {
                  setD(() => err = ar ? 'اكتب سعر أكبر من صفر' : 'Enter a price above zero');
                  return;
                }
                try {
                  await saveServicePrice(s, v);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } on ApiException catch (e) {
                  setD(() => err = e.message);
                }
              },
              child: Text(ar ? 'حفظ' : 'Save'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(ar ? 'الخدمات والأسعار' : 'Services and prices')),
      body: FutureBuilder<List<ServicePrice>>(
        future: _f,
        builder: (context, snap) {
          if (snap.hasError) {
            final e = snap.error;
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(e is ApiException ? e.message : '$e', textAlign: TextAlign.center)));
          }
          if (!snap.hasData) return const SkeletonList();
          final items = snap.data!;
          final cats = <String, List<ServicePrice>>{};
          for (final s in items) { cats.putIfAbsent(s.categoryId, () => []).add(s); }
          return ListView(padding: const EdgeInsets.all(16), children: [
            for (final g in cats.values) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                child: Text(ar ? g.first.categoryAr : g.first.categoryEn,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Brand.heading(context))),
              ),
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Column(children: [
                  for (var i = 0; i < g.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      title: Text(ar ? g[i].nameAr : g[i].nameEn),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(g[i].price == null ? (ar ? 'غير محدد' : 'Not set') : '${g[i].price!.toStringAsFixed(0)} ${ar ? 'ج.م' : 'EGP'}',
                            style: TextStyle(fontWeight: FontWeight.w800, color: g[i].price == null ? Brand.subtext(context) : null)),
                        const SizedBox(width: 8),
                        const Icon(Icons.edit, size: 18),
                      ]),
                      onTap: () => _edit(g[i]),
                    ),
                  ],
                ]),
              ),
            ],
          ]);
        },
      ),
    );
  }
}
