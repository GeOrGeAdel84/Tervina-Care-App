import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/brand.dart';
import '../data/batoul.dart';
import '../data/contact.dart';
import '../i18n.dart';
import 'home_button.dart';

/// معرض البتول للمستلزمات والأجهزة الطبية: the shop's poster, its details,
/// and its four numbers, each of which opens a WhatsApp chat.
class ShowroomScreen extends StatelessWidget {
  const ShowroomScreen({super.key});

  Future<void> _openLink(BuildContext context, String url) async {
    final u = Uri.parse(url);
    if (!await launchUrl(u, mode: LaunchMode.externalApplication) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(url)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(
        leading: const BackButton(),
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset(Batoul.logoAsset, height: 28,
              errorBuilder: (_, __, ___) => const Icon(Icons.storefront, size: 24)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(ar ? 'معرض البتول' : 'El-Batoul showroom',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
        ]),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
        // 1) the shop's own poster, full width and uncropped
        Card(
          key: const ValueKey('batoul_poster'),
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: AspectRatio(
            aspectRatio: 1280 / 623,
            child: Image.asset(Batoul.posterAsset, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Container(
                    color: Batoul.cream,
                    alignment: Alignment.center,
                    child: Icon(Icons.storefront, size: 56, color: Batoul.teal))),
          ),
        ),
        const SizedBox(height: 18),

        // 2) the details, written out
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF12303A)
                : Batoul.cream,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Batoul.gold.withValues(alpha: .45)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ar ? Batoul.nameAr : Batoul.nameEn,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Batoul.teal)),
            const SizedBox(height: 6),
            Text(ar ? Batoul.taglineAr : Batoul.taglineEn,
                style: TextStyle(fontSize: 13, color: Brand.subtext(context))),
            const SizedBox(height: 14),
            _row(context, Icons.place_outlined, ar ? Batoul.addressAr : Batoul.addressEn),
            const SizedBox(height: 8),
            _row(context, Icons.local_shipping_outlined, ar ? Batoul.deliveryAr : Batoul.deliveryEn),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _openLink(context, Batoul.facebookUrl),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  const Icon(Icons.facebook, size: 18, color: Color(0xFF1877F2)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ar ? 'صفحة الفيسبوك بتاعة المعرض' : 'The showroom Facebook page',
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF1877F2)),
                    ),
                  ),
                  const Icon(Icons.open_in_new, size: 15, color: Color(0xFF1877F2)),
                ]),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 18),

        // 3) the four numbers: WhatsApp first, call next to it
        Text(ar ? 'اطلب على واتساب' : 'Order on WhatsApp',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Brand.heading(context))),
        const SizedBox(height: 4),
        Text(ar ? 'اختار أي رقم، وهنرد عليك على طول' : 'Pick any number and we answer right away',
            style: TextStyle(fontSize: 12.5, color: Brand.subtext(context))),
        const SizedBox(height: 10),
        for (final p in Batoul.phones)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Batoul.teal,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                key: ValueKey('batoul_wa_$p'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => openWa(context, p, text: ar ? 'عايز أطلب من معرض البتول' : 'I would like to order from El-Batoul'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    const Icon(Icons.chat, color: Colors.white, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(p,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: .5)),
                    ),
                    CallButton(phone: p, size: 20),
                  ]),
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text(ar ? Batoul.mottoAr : Batoul.mottoEn,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Batoul.gold)),
      ]),
    );
  }

  Widget _row(BuildContext context, IconData icon, String text) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 17, color: Batoul.teal),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13.5, height: 1.45))),
      ]);
}
