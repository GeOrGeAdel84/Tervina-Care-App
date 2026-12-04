import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../data/repository.dart';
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
  List<ServiceItem>? _items;

  Future<void> _show() async {
    if (_entry != null) return;
    _items ??= await widget.repo.servicesFor(widget.category.id);
    if (!mounted || _entry != null) return;
    final ar = i18n.isAr;
    final items = _items!;
    _entry = OverlayEntry(
      builder: (ctx) => Positioned(
        width: 300,
        child: CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.center,
          followerAnchor: Alignment.center,
          child: IgnorePointer(
            child: Material(
              key: const ValueKey('hover_card'),
              elevation: 8,
              shadowColor: Colors.black38,
              surfaceTintColor: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              color: Theme.of(ctx).cardColor,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.category.name(ar), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 6),
                  if (items.length == 1)
                    Text(items.first.desc(ar), style: const TextStyle(fontSize: 12.5, height: 1.6))
                  else
                    for (final s in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• ${s.name(ar)}: ${s.desc(ar)}', style: const TextStyle(fontSize: 12, height: 1.5)),
                      ),
                ]),
              ),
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
        child: MouseRegion(onEnter: (_) => _show(), onExit: (_) => _hide(), child: widget.child),
      );
}
