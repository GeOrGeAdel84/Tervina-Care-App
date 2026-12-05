import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../i18n.dart';
import 'account.dart';
import 'home_button.dart';

/// One rental item: the name a medical supplier would use, plus what it is for.
class _Item {
  final String id, nameAr, nameEn, noteAr, noteEn;
  final String? image;
  const _Item(this.id, this.nameAr, this.nameEn, this.noteAr, this.noteEn, {this.image});
}

/// The rental list, worded the way a medical supplier lists it.
const _items = <_Item>[
  _Item('cpap', 'جهاز CPAP', 'CPAP machine', 'ضغط هواء موجب مستمر — لحالات انقطاع النفس أثناء النوم',
      'Continuous positive airway pressure, for sleep apnoea', image: 'assets/images/ai/cpap.jpg'),
  _Item('bipap', 'جهاز BiPAP', 'BiPAP machine', 'ضغط هواء موجب ثنائي المستوى — للحالات اللي محتاجة مساعدة تنفس أكبر',
      'Bilevel positive airway pressure, when breathing needs more support', image: 'assets/images/ai/bipap.jpg'),
  _Item('o2_5', 'مولد أكسجين ٥ لتر', 'Oxygen generator, 5 litres', 'جهاز تركيز أكسجين ٥ لتر/دقيقة',
      'Oxygen concentrator, 5 litres per minute', image: 'assets/images/ai/o2_5.jpg'),
  _Item('o2_10', 'مولد أكسجين ١٠ لتر', 'Oxygen generator, 10 litres', 'جهاز تركيز أكسجين ١٠ لتر/دقيقة',
      'Oxygen concentrator, 10 litres per minute', image: 'assets/images/ai/o2_10.jpg'),
  _Item('cylinder', 'أسطوانة أكسجين', 'Oxygen cylinder', 'أسطوانة أكسجين طبية بالمنظم',
      'A medical oxygen cylinder with its regulator', image: 'assets/images/ai/cylinder.jpg'),
  _Item('chair', 'كرسي متحرك طبي', 'Wheelchair', 'كرسي متحرك للمريض داخل البيت وخارجه',
      'A wheelchair for the patient at home and outside', image: 'assets/images/ai/wheelchair.jpg'),
  _Item('mattress', 'مرتبة هوائية', 'Air mattress', 'مرتبة هوائية مضادة لقرح الفراش',
      'An alternating-pressure air mattress to prevent bed sores', image: 'assets/images/ai/mattress.jpg'),
  _Item('suction', 'جهاز شفط بلغم', 'Suction machine', 'شفاط بلغم كهربائي للاستخدام في البيت',
      'An electric phlegm suction device for home use', image: 'assets/images/ai/suction.jpg'),
  _Item('vac', 'جهاز فاكيوم', 'Vacuum (VAC) device', 'جهاز فاكيوم لشفط إفرازات الجروح',
      'A vacuum device for wound secretions', image: 'assets/images/ai/vac.jpg'),
];

/// الأجهزة الطبية — إيجار: the customer picks as many items as the case needs in one request.
class RentalScreen extends StatefulWidget {
  const RentalScreen({super.key});
  @override
  State<RentalScreen> createState() => _RentalScreenState();
}

class _RentalScreenState extends State<RentalScreen> {
  final _picked = <String>{};

  void _toggle(String id) => setState(() => _picked.contains(id) ? _picked.remove(id) : _picked.add(id));

  void _order() {
    final ar = i18n.isAr;
    final names = [for (final i in _items) if (_picked.contains(i.id)) i.name(ar)];
    if (names.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ar ? 'اختار حاجة واحدة على الأقل' : 'Pick at least one item')));
      return;
    }
    final notes = ar
        ? 'طلب تأجير:\n• ${names.join('\n• ')}'
        : 'Rental request:\n• ${names.join('\n• ')}';
    startOrder(context, names.join('، '), serviceId: 'q2', prefillNotes: notes);
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton(), title: Text(ar ? 'تأجير الأجهزة الطبية' : 'Rent medical equipment')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 130), children: [
        Text(ar ? 'اختار اللي محتاجه' : 'Choose what you need',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(ar ? 'تقدر تختار أكتر من حاجة في نفس الطلب' : 'You can pick more than one item in the same request',
            style: TextStyle(fontSize: 13, color: Brand.subtext(context))),
        const SizedBox(height: 14),
        for (final i in _items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _tile(context, i),
          ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF16233A) : Brand.softBlue,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.info_outline, size: 17, color: Brand.accent(context)),
              const SizedBox(width: 8),
              Text(ar ? 'الحالات الشائعة' : 'Common cases',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            ]),
            const SizedBox(height: 8),
            Text(
                ar
                    ? '• مريض التنفس: CPAP أو BiPAP مع مولد أكسجين ٥ أو ١٠ لتر\n• مريض الفاكيوم: معاه جهاز شفط'
                    : '• Breathing patient: CPAP or BiPAP with a 5 or 10 litre oxygen generator\n• Vacuum patient: also takes a suction machine',
                style: const TextStyle(fontSize: 13, height: 1.6)),
          ]),
        ),
        const SizedBox(height: 10),
        Text(
            ar
                ? 'صور الأجهزة: Wikimedia Commons — CC BY-SA وCC BY وملكية عامة'
                : 'Equipment photos: Wikimedia Commons — CC BY-SA, CC BY and public domain',
            style: TextStyle(fontSize: 10.5, color: Brand.subtext(context))),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: ElevatedButton.icon(
            key: const ValueKey('rental_order'),
            onPressed: _order,
            icon: const Icon(Icons.send),
            label: Text(ar
                ? (_picked.isEmpty ? 'اطلب الخدمة' : 'اطلب ${_picked.length} صنف')
                : (_picked.isEmpty ? 'Request' : 'Request ${_picked.length} items')),
          ),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, _Item i) {
    final ar = i18n.isAr;
    final on = _picked.contains(i.id);
    return InkWell(
      key: ValueKey('rent_${i.id}'),
      borderRadius: BorderRadius.circular(16),
      onTap: () => _toggle(i.id),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? Brand.primary : Colors.black12, width: on ? 1.6 : 1),
        ),
        child: Row(children: [
          if (i.image != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(i.image!, width: 72, height: 56, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                      width: 72, height: 56, color: Brand.softBlue,
                      child: Icon(Icons.medical_services, color: Brand.primary, size: 24))),
            )
          else
            Container(
              width: 72, height: 56,
              decoration: BoxDecoration(color: Brand.softBlue, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.medical_services, color: Brand.primary, size: 24),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i.name(ar), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(i.note(ar), style: TextStyle(fontSize: 12, height: 1.4, color: Brand.subtext(context))),
            ]),
          ),
          const SizedBox(width: 8),
          Icon(on ? Icons.check_circle : Icons.radio_button_unchecked,
              color: on ? Brand.primary : Brand.subtext(context), size: 22),
        ]),
      ),
    );
  }
}

extension on _Item {
  String name(bool ar) => ar ? nameAr : nameEn;
  String note(bool ar) => ar ? noteAr : noteEn;
}
