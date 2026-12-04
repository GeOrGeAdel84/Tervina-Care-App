import 'dart:math';
import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../data/repository.dart';
import '../data/services_layout.dart';
import '../i18n.dart';
import 'home_button.dart';
import 'browse.dart';

/// Settings screen: the customer picks how the services look on the home screen.
/// The choice is saved on the phone and the home screen swaps layouts at once.
class ServicesLayoutScreen extends StatelessWidget {
  const ServicesLayoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton()),
      body: ValueListenableBuilder<ServicesLayout>(
        valueListenable: servicesLayout,
        builder: (context, cur, _) => ListView(padding: const EdgeInsets.all(16), children: [
          Text(ar ? 'شكل الخدمات' : 'Services style',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(ar ? 'اختار الشكل اللي يريحك في الصفحة الرئيسية. تقدر تغيره في أي وقت.' : 'Pick how services look on the home screen. You can change it any time.',
              style: TextStyle(fontSize: 13, color: Brand.subtext(context))),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _card(context, ServicesLayout.classic, ar ? 'الكلاسيكي' : 'Classic', ar ? 'صور كبيرة في شبكة' : 'Big photos in a grid', cur, const _ClassicPreview())),
            const SizedBox(width: 12),
            Expanded(child: _card(context, ServicesLayout.orbit, ar ? 'دائري' : 'Orbit', ar ? 'لف الحلقة واختار' : 'Turn the ring to choose', cur, const _OrbitPreview())),
          ]),
        ]),
      ),
    );
  }

  Widget _card(BuildContext context, ServicesLayout l, String title, String sub, ServicesLayout cur, Widget preview) {
    final sel = l == cur;
    return InkWell(
      key: ValueKey('layout_${l.name}'),
      borderRadius: BorderRadius.circular(18),
      onTap: () => chooseServicesLayout(l),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: sel ? Brand.accent(context) : Theme.of(context).dividerColor, width: sel ? 2.5 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: .82,
            child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Container(color: Brand.softBlue, padding: const EdgeInsets.all(8), child: preview)),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
            if (sel) Icon(Icons.check_circle, color: Brand.accent(context), size: 20),
          ]),
          Text(sub, style: TextStyle(fontSize: 11, color: Brand.subtext(context))),
        ]),
      ),
    );
  }
}

Widget _photo(int i, {BoxShape shape = BoxShape.rectangle, double radius = 10}) {
  final c = MockCareRepository.categoriesSeed[i % MockCareRepository.categoriesSeed.length];
  final im = Image.asset(c.imagePath, fit: BoxFit.cover, alignment: photoAlignment(c.imagePath),
      errorBuilder: (_, __, ___) => Container(color: Brand.primary));
  return shape == BoxShape.circle ? ClipOval(child: im) : ClipRRect(borderRadius: BorderRadius.circular(radius), child: im);
}

class _ClassicPreview extends StatelessWidget {
  const _ClassicPreview();
  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(child: Row(children: [Expanded(child: _photo(0)), const SizedBox(width: 6), Expanded(child: _photo(1))])),
        const SizedBox(height: 6),
        Expanded(flex: 2, child: SizedBox(width: double.infinity, child: _photo(2))),
        const SizedBox(height: 6),
        Expanded(child: Row(children: [Expanded(child: _photo(3)), const SizedBox(width: 6), Expanded(child: _photo(4))])),
      ]);
}

class _OrbitPreview extends StatelessWidget {
  const _OrbitPreview();
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, b) {
        final s = min(b.maxWidth, b.maxHeight);
        final c = s / 2, r = s * .38;
        return Center(
          child: SizedBox(width: s, height: s, child: Stack(children: [
            Positioned(left: c - r, top: c - r, child: Container(width: r * 2, height: r * 2, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Brand.medicalBlue.withValues(alpha: .4))))),
            for (var k = 0; k < 8; k++)
              Positioned(
                left: c + r * cos(-pi / 2 + k * pi / 4) - s * .09,
                top: c + r * sin(-pi / 2 + k * pi / 4) - s * .09,
                child: SizedBox(width: s * .18, height: s * .18, child: _photo(k == 2 ? 8 : k + (k > 1 ? 1 : 0), shape: BoxShape.circle)),
              ),
            Positioned(left: c - s * .2, top: c - s * .2, child: SizedBox(width: s * .4, height: s * .4, child: _photo(2, shape: BoxShape.circle))),
            Positioned(left: c - 8, top: -4, child: const Icon(Icons.arrow_drop_down, size: 18, color: Brand.heartRed)),
          ])),
        );
      });
}
