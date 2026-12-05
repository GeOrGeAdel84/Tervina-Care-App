import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../data/repository.dart';
import '../data/care_gender.dart';
import '../i18n.dart';

/// Before a care order starts: two picture choices, a male nurse and a female nurse.
/// Returns 'male', 'female', or null when the customer closes it.
Future<String?> askCaregiverGender(BuildContext context) {
  final ar = i18n.isAr;
  Widget choice(BuildContext ctx, String g) => Expanded(
        child: InkWell(
          key: ValueKey('gender_$g'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.pop(ctx, g),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 0.78,
              child: Stack(fit: StackFit.expand, children: [
                Image.asset('assets/images/ai/care_$g.jpg', fit: BoxFit.cover, alignment: Alignment.topCenter,
                    errorBuilder: (_, __, ___) => Container(
                        color: Brand.softBlue, child: Icon(g == 'male' ? Icons.man : Icons.woman, size: 56, color: Brand.primary))),
                Container(
                    decoration: const BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xCC000000)], stops: [.55, 1]))),
                Positioned(
                  bottom: 10, left: 8, right: 8,
                  child: Text(g == 'male' ? (ar ? 'ممرض' : 'Male nurse') : (ar ? 'ممرضة' : 'Female nurse'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                ),
              ]),
            ),
          ),
        ),
      );
  return showDialog<String>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(ar ? 'عايز مقدم الرعاية ذكر ولا أنثى؟' : 'Who should look after the patient?',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(ar ? 'الاختيار ده هيتسجل في الطلب ومش هيتغير' : 'This is saved on the order and cannot be changed',
              style: TextStyle(fontSize: 12.5, color: Brand.subtext(ctx))),
          const SizedBox(height: 14),
          Row(children: [choice(ctx, 'male'), const SizedBox(width: 12), choice(ctx, 'female')]),
        ]),
      ),
    ),
  );
}

/// After the caregiver: how long the nurse stays — 8, 12, 24 hours, or a one-off home visit.
/// Returns '8h', '12h', '24h', 'visit', or null when the customer closes it.
Future<String?> askCareShift(BuildContext context) {
  final ar = i18n.isAr;
  Widget option(BuildContext ctx, String id, IconData icon) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: Theme.of(ctx).brightness == Brightness.dark ? const Color(0xFF16233A) : Brand.softBlue,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: ValueKey('shift_$id'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.pop(ctx, id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(children: [
                Icon(icon, size: 19, color: Brand.accent(ctx)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(careShiftLabel(id, ar),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                Icon(Icons.chevron_left, size: 18, color: Brand.subtext(ctx)),
              ]),
            ),
          ),
        ),
      );
  return showDialog<String>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ar ? 'نظام التشغيل' : 'How long do you need the nurse?',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(ar ? 'اختار مدة البقاء أو خدمة زيارة منزلية' : 'Choose the shift, or a one-off home visit',
              style: TextStyle(fontSize: 12.5, color: Brand.subtext(ctx))),
          const SizedBox(height: 14),
          option(ctx, '8h', Icons.schedule),
          option(ctx, '12h', Icons.schedule),
          option(ctx, '24h', Icons.nightlight_round),
          option(ctx, 'visit', Icons.home_outlined),
        ]),
      ),
    ),
  );
}

/// The home services to pick from when the shift is a home visit.
/// Returns the picked service ids, or null when the customer closes it.
Future<List<String>?> askHomeVisitServices(BuildContext context, List<ServiceItem> services) {
  final ar = i18n.isAr;
  final picked = <String>{};
  return showDialog<List<String>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ar ? 'خدمات الزيارة المنزلية' : 'Home visit services',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(ar ? 'اختار اللي محتاجه' : 'Pick what the patient needs',
                style: TextStyle(fontSize: 12.5, color: Brand.subtext(ctx))),
            const SizedBox(height: 10),
            Flexible(
              child: SingleChildScrollView(
                child: Column(children: [
                  for (final s in services)
                    CheckboxListTile(
                      key: ValueKey('hvs_${s.id}'),
                      dense: true,
                      value: picked.contains(s.id),
                      title: Text(s.name(ar), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      onChanged: (v) => setState(() => v == true ? picked.add(s.id) : picked.remove(s.id)),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(ar ? 'إلغاء' : 'Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  key: const ValueKey('hvs_done'),
                  onPressed: picked.isEmpty ? null : () => Navigator.pop(ctx, picked.toList()),
                  child: Text(ar ? 'تم' : 'Done'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    ),
  );
}

/// The whole care-team path, in the order he asked for: the caregiver first (male shown first),
/// then the shift, then — for a home visit — the services.
Future<bool> startCareTeamChoices(BuildContext context, CareRepository repo, ServiceCategory sc) async {
  clearCareChoices();
  final g = await askCaregiverGender(context);
  if (g == null || !context.mounted) return false;
  careGender.value = g;
  final shift = await askCareShift(context);
  if (shift == null || !context.mounted) return false;
  careShift.value = shift;
  if (shift == 'visit') {
    final items = <ServiceItem>[];
    items.addAll(await repo.servicesFor(sc.id));
    if (sc.id != 'care_nurse') items.addAll(await repo.servicesFor('care_nurse'));
    if (!context.mounted) return false;
    final picked = await askHomeVisitServices(context, items);
    if (picked == null || !context.mounted) return false;
    careVisitServices.value = picked;
  }
  return true;
}

/// Three short points per care type for the hover card: [Arabic, English].
const _hoverBullets = <String, List<List<String>>>{
  'care_companion': [
    ['الجلوس والمؤانسة ومتابعة حالة المريض', 'Sitting, company and follow-up'],
    ['العناية بالنظافة الشخصية للمريض بالكامل (الاستحمام والعناية بالفم والشعر وتغيير الملابس)', 'Full personal hygiene: bathing, mouth and hair care, changing clothes'],
    ['المساعدة في الأكل والشرب والحركة داخل البيت', 'Help with eating, drinking and moving at home'],
    ['تذكير المريض بمواعيد الدواء', 'Reminding medicine times'],
    ['مرافقة المريض للمستشفى أو العيادة أو الفحوصات', 'Going with them to hospital, clinic or tests'],
    ['لا يقوم بأي إجراء تمريضي', 'No nursing procedures'],
  ],
  'care_assistant': [
    ['المساعدة في الاستحمام والنظافة الشخصية وتغيير الملابس', 'Bathing, hygiene and changing clothes'],
    ['تغيير وضع المريض للوقاية من قرح الفراش', 'Repositioning to prevent bed sores'],
    ['قياس الضغط والنبض والحرارة والسكر وتسجيلها', 'Blood pressure, pulse, temperature and sugar readings'],
    ['إعطاء الأدوية بالفم حسب الجدول', 'Oral medicine on schedule'],
    ['المساعدة في الرعاية اليومية تحت إشراف التمريض', 'Daily care support under nursing supervision'],
  ],
  'care_nurse': [
    ['حقن عضلي ووريدي وتركيب كانيولا ومحاليل', 'IM and IV injections, cannula and IV fluids'],
    ['غيار الجروح وفك الغرز والقدم السكري', 'Dressings, stitch removal, diabetic foot care'],
    ['تركيب قسطرة بولية تحت إشراف الطبيب', 'Urinary catheter under a doctor supervision'],
    ['تركيب رايل (أنبوب التغذية)', 'Feeding tube (Ryle) placement'],
    ['تمريض الأطفال وتشفيط البلغم', 'Pediatric nursing and phlegm suction'],
    ['متابعة العلامات الحيوية وتسجيلها', 'Vitals monitoring and recording'],
  ],
  'care_icu': [
    ['متابعة جهاز التنفس والأكسجين وتغيير الأجهزة', 'Ventilator and oxygen follow-up, device changes'],
    ['الشفط والتغذية بالأنبوبة والقسطرة', 'Suction, tube feeding and catheters'],
    ['مراقبة مستمرة للعلامات الحيوية والمحاليل والحقن الوريدية', 'Continuous vitals, fluids and IV monitoring'],
    ['التعامل مع الطوارئ بالتنسيق مع الطبيب المعالج', 'Emergencies with the treating doctor'],
    ['رعاية ما بعد العمليات والمرضى المتصلين بأجهزة', 'Post-operation and device-dependent care'],
  ],
};

/// Desktop and web only: hovering with a mouse shows a card with what the type does.
/// Touch screens never hover, so phones keep the plain behaviour (the description is on the page).
class HoverInfo extends StatefulWidget {
  final Widget child;
  final CareRepository repo;
  final ServiceCategory category;
  const HoverInfo({super.key, required this.child, required this.repo, required this.category});
  @override
  State<HoverInfo> createState() => _HoverInfoState();
}

class _HoverInfoState extends State<HoverInfo> {
  final _link = LayerLink();
  OverlayEntry? _entry;

  Future<void> _show() async {
    if (_entry != null) return;
    if (!mounted || _entry != null) return;
    final ar = i18n.isAr;
    final bullets = (_hoverBullets[widget.category.id] ?? const <List<String>>[]);
    if (bullets.isEmpty) return;
    final c = widget.category;
    _entry = OverlayEntry(
      builder: (ctx) => Positioned(
        width: 240,
        child: CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.center,
          followerAnchor: Alignment.center,
          child: IgnorePointer(
            child: Material(
              key: const ValueKey('hover_card'),
              elevation: 10,
              shadowColor: Colors.black26,
              surfaceTintColor: Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              color: Theme.of(ctx).cardColor,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  color: Brand.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  child: Row(children: [
                    Icon(c.icon, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(c.name(ar),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5)),
                    ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final b in bullets)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(Icons.check_circle, size: 15, color: Brand.primary),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(ar ? b[0] : b[1], style: const TextStyle(fontSize: 13, height: 1.35))),
                        ]),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_entry!);
  }

  void _hide() {
    _entry?.remove();
    _entry = null;
  }

  @override
  void dispose() {
    _hide();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CompositedTransformTarget(
        link: _link,
        child: MouseRegion(
          onEnter: (_) => _show(),
          onExit: (_) => _hide(),
          // Phones have no hover: a long press shows the same card.
          child: GestureDetector(
            onLongPressStart: (_) => _show(),
            onLongPressEnd: (_) => _hide(),
            onLongPressCancel: _hide,
            child: widget.child,
          ),
        ),
      );
}
