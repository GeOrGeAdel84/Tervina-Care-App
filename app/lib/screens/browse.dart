import 'home_button.dart';
import 'package:flutter/material.dart';
import '../widgets/skeleton.dart';
import '../config/brand.dart';
import '../data/repository.dart';
import '../i18n.dart';
import 'account.dart';
import 'avatar.dart';
import 'notifications.dart';
import '../data/services_layout.dart';
import '../data/care_gender.dart';
import 'care_widgets.dart';
import 'orbit_services.dart';
import 'rental.dart';
import 'showroom.dart';
import '../session.dart';

/// One scrim for every photo surface, so white text always has the same contrast.
const _scrim = DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0.25, 1.0],
      colors: [Colors.transparent, Color(0xD9061A3A)],
    ),
  ),
);

/// Room photos that are AI-generated or AI-enhanced: they must carry the
/// "illustration" tag wherever they are shown large.
const _illustrationAssets = {
  'assets/images/ai/ch1.jpg',
  'assets/images/ai/ch2.jpg',
  'assets/images/ai/ch3.jpg',
  'assets/images/ai/ch4.jpg',
};

class _IllustrationTag extends StatelessWidget {
  const _IllustrationTag();
  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.auto_awesome, size: 11, color: Colors.white),
        const SizedBox(width: 4),
        Text(ar ? 'صورة توضيحية' : 'Illustration',
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Care-home gallery: the best edited room shots first (tagged), then the real
/// photos of the home. Order: hero reception, single, double, triple, quad,
/// then reception seating, cherry single, panda room, triple, bathroom.
const _careHomeGallery = [
  'assets/images/carehome/g1.jpg',
  'assets/images/carehome/e1.jpg',
  'assets/images/carehome/e2.jpg',
  'assets/images/carehome/e3.jpg',
  'assets/images/carehome/e4.jpg',
  'assets/images/carehome/g2.jpg',
  'assets/images/carehome/g6.jpg',
];

/// Edited room shots inside the gallery: they carry the illustration tag.
const _editedGalleryAssets = {
  'assets/images/carehome/e1.jpg',
  'assets/images/carehome/e2.jpg',
  'assets/images/carehome/e3.jpg',
  'assets/images/carehome/e4.jpg',
};

class _CareHomeGallery extends StatelessWidget {
  const _CareHomeGallery();

  Widget _tile(BuildContext context, int i, double h) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showDialog(
            context: context,
            builder: (_) => _GalleryViewer(initial: i)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: h,
            width: double.infinity,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset(_careHomeGallery[i], fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(color: Brand.softBlue)),
              if (_editedGalleryAssets.contains(_careHomeGallery[i]))
                const Positioned(top: 8, left: 8, child: _IllustrationTag()),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 4),
      Row(children: [
        const Icon(Icons.photo_library_outlined, size: 18, color: Brand.primary),
        const SizedBox(width: 8),
        Text(ar ? 'معرض صور الدار' : 'Home photo gallery',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Brand.heading(context))),
      ]),
      const SizedBox(height: 12),
      // Mosaic: one hero photo on top, mixed tiles below (phone-gallery style).
      _tile(context, 0, 200),
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _tile(context, 1, 296)),
        const SizedBox(width: 8),
        Expanded(child: Column(children: [
          _tile(context, 2, 144),
          const SizedBox(height: 8),
          _tile(context, 3, 144),
        ])),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _tile(context, 4, 144)),
        const SizedBox(width: 8),
        Expanded(child: _tile(context, 5, 144)),
      ]),
      const SizedBox(height: 8),
      _tile(context, 6, 144),
    ]);
  }
}

/// Full-screen swipeable photo viewer for the care-home gallery.
class _GalleryViewer extends StatefulWidget {
  final int initial;
  const _GalleryViewer({required this.initial});
  @override
  State<_GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends State<_GalleryViewer> {
  late final PageController _controller = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: EdgeInsets.zero,
      child: Stack(children: [
        PageView.builder(
          controller: _controller,
          itemCount: _careHomeGallery.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (_, i) => InteractiveViewer(
            panEnabled: false,
            child: Center(child: Image.asset(_careHomeGallery[i], fit: BoxFit.contain)),
          ),
        ),
        Positioned(
          top: 12, left: 12,
          child: IconButton(
            icon: const Icon(Icons.close, color: Colors.white, size: 26),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        Positioned(
          top: 24, right: 20,
          child: Text('${_index + 1} / ${_careHomeGallery.length}',
              textDirection: TextDirection.ltr,
              style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

Widget _step(String n, String text) => Builder(builder: (context) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        CircleAvatar(radius: 12, backgroundColor: Brand.softBlue,
            child: Text(n, style: const TextStyle(fontSize: 12, color: Brand.primary, fontWeight: FontWeight.w800))),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13.5, height: 1.4))),
      ]),
    ));

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(children: [
      Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: dark ? Brand.nightNavy : Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: EdgeInsets.all(dark ? 5 : 3),
            child: Image.asset(dark ? Brand.logoAssetGold : Brand.logoAsset, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(Icons.home_filled, size: 40, color: Brand.accent(context))),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(i18n.isAr ? Brand.nameAr : Brand.nameEn,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Brand.heading(context))),
          const SizedBox(height: 2),
          Text(i18n.t('app_tagline'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Brand.subtext(context))),
        ]),
      ),
      const NotificationBell(),
      ListenableBuilder(
        listenable: session,
        builder: (context, _) => session.role != Role.patient
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: InkWell(
                  key: const ValueKey('homeAvatar'),
                  customBorder: const CircleBorder(),
                  onTap: () => shellTab.value = 2,
                  child: const UserAvatar(role: Role.patient, radius: 22),
                ),
              ),
      ),
    ]);
  }
}

/// Which part of a photo stays visible when a card crops it. Portraits keep the head:
/// the nursing photo has the nurse's face near the top edge, and a wide card would
/// otherwise cut it off at the centre.
Alignment photoAlignment(String? path) {
  final p = path ?? '';
  if (p.endsWith('cat_nursing.jpg')) return const Alignment(0, -1);
  if (p.endsWith('care_nurse_male.jpg')) return const Alignment(0, -0.6);
  return Alignment.center;
}

class HomeScreen extends StatelessWidget {
  final CareRepository repo;
  const HomeScreen({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
      const BrandHeader(),
      const SizedBox(height: 16),
      TextField(
        readOnly: true,
        decoration: InputDecoration(
          hintText: i18n.t('search_hint'),
          prefixIcon: const Icon(Icons.search),
        ),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Brand.navy, Brand.primary, Brand.medicalBlue]),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(i18n.t('mock_banner'),
                    maxLines: 1, softWrap: false,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 6),
              Text(ar ? Brand.coverageAr : Brand.coverageEn,
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            padding: const EdgeInsets.all(5),
            child: Image.asset(Brand.logoAsset, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(Icons.home_work, color: Brand.accent(context), size: 44)),
          ),
        ]),
      ),
      const SizedBox(height: 20),
      Text(i18n.t('our_services'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      ValueListenableBuilder<ServicesLayout>(
        valueListenable: servicesLayout,
        builder: (context, layout, _) => FutureBuilder<List<ServiceCategory>>(
        future: repo.categories(),
        builder: (context, snap) {
          if (!snap.hasData && !snap.hasError) return const SkeletonGrid();
          final l = snap.data ?? const <ServiceCategory>[];
          if (layout == ServicesLayout.orbit && l.isNotEmpty) return OrbitServices(repo: repo, cats: l);
          Widget tile(int i) => Expanded(
              child: AspectRatio(aspectRatio: 1.05, child: _serviceCard(context, l[i])));
          Widget pair(int i) => Row(children: [
                tile(i),
                const SizedBox(width: 12),
                if (i + 1 < l.length) tile(i + 1) else const Expanded(child: SizedBox()),
              ]);
          // Two cards per row; an odd last card runs full width so the grid never ends on a gap.
          final rows = <Widget>[];
          for (var i = 0; i < l.length; i += 2) {
            if (i > 0) rows.add(const SizedBox(height: 12));
            final last = i == l.length - 1;
            rows.add(last
                ? AspectRatio(aspectRatio: 1.05 * 2 + 0.16, child: _serviceCard(context, l[i]))
                : pair(i));
          }
          return Column(children: rows);
        },
      )),
      const SizedBox(height: 16),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
          child: _ActionTile(
            color: Brand.heartRed, icon: Icons.emergency, label: i18n.t('emergency'),
            onTap: () {},
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ActionTile(
            color: Brand.medicalBlue, icon: Icons.video_call, label: i18n.t('online_doctor'),
            onTap: () {},
          ),
        ),
      ]),
    ]);
  }

  Widget _serviceCard(BuildContext context, ServiceCategory c) {
    final ar = i18n.isAr;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () async {
        if (c.hasChildren) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => SubCategoryScreen(repo: repo, category: c)));
          return;
        }
        final items = await repo.servicesFor(c.id);
        if (!context.mounted) return;
        Navigator.push(context, MaterialPageRoute(builder: (_) => items.length == 1
            ? ServiceDetailScreen(repo: repo, service: items.first, category: c)
            : CategoryScreen(repo: repo, category: c)));
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(fit: StackFit.expand, children: [
          Image.asset(c.imagePath, fit: BoxFit.cover, alignment: photoAlignment(c.imagePath),
              errorBuilder: (_, __, ___) => Container(
                  color: Brand.softBlue,
                  child: Icon(c.icon, color: Brand.primary, size: 40))),
          _scrim,
          Positioned(
            bottom: 10, right: 12, left: 12,
            child: SizedBox(
              height: 38,
              child: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: Text(c.name(ar),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        height: 1.25)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionTile({required this.color, required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: color, borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16), onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          ]),
        ),
      ),
    );
  }
}

/// The step between a category and its lists, for example Doctor visit: Specialist or Consultant.
/// Each choice opens the normal list screen of that sub-category.
class SubCategoryScreen extends StatelessWidget {
  final CareRepository repo;
  final ServiceCategory category;
  const SubCategoryScreen({super.key, required this.repo, required this.category});

  /// A care type with one service opens that service; the rest open their list.
  /// The caregiver gender is asked later, when the customer taps order.
  Future<void> _open(BuildContext context, ServiceCategory sc) async {
    if (category.id == 'careteam') {
      final ok = await startCareTeamChoices(context, repo, sc);
      if (!ok || !context.mounted) return;
    }
    final items = await repo.servicesFor(sc.id);
    if (!context.mounted) return;
    Navigator.push(context, MaterialPageRoute(
        builder: (_) => items.length == 1 && category.id == 'careteam'
            ? ServiceDetailScreen(repo: repo, service: items.first, category: sc)
            : CategoryScreen(repo: repo, category: sc)));
  }

  Widget _hover(ServiceCategory sc, Widget tile) =>
      category.id == 'careteam' ? HoverInfo(repo: repo, category: sc, child: tile) : tile;

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton()),
      body: FutureBuilder<List<ServiceCategory>>(
        future: repo.subcategories(category.id),
        builder: (context, snap) {
          final subs = snap.data ?? const <ServiceCategory>[];
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(category.name(ar), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(category.id == 'careteam' ? (ar ? 'اختار نوع الرعاية' : 'Choose the care type') : (ar ? 'اختار نوع الطبيب' : 'Choose the doctor type'),
                style: TextStyle(fontSize: 13, color: Brand.subtext(context))),
            const SizedBox(height: 16),
            if (!snap.hasData && !snap.hasError) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
            for (final sc in subs)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _hover(sc, InkWell(
                  key: ValueKey('sub_${sc.id}'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _open(context, sc),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: SizedBox(
                      height: 190,
                      child: Stack(fit: StackFit.expand, children: [
                        Image.asset(sc.imagePath, fit: BoxFit.cover, alignment: photoAlignment(sc.imagePath),
                            errorBuilder: (_, __, ___) => Container(
                                decoration: const BoxDecoration(gradient: LinearGradient(colors: [Brand.primary, Brand.medicalBlue])),
                                child: Icon(sc.icon, color: Colors.white, size: 56))),
                        _scrim,
                        Positioned(
                          bottom: 14, right: 16, left: 16,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(sc.name(ar),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22)),
                            if (category.id == 'careteam') ...[
                              const SizedBox(height: 2),
                              Text(sc.desc(ar), style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4)),
                            ],
                          ]),
                        ),
                      ]),
                    ),
                  )),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class CategoryScreen extends StatelessWidget {
  final CareRepository repo;
  final ServiceCategory category;
  const CategoryScreen({super.key, required this.repo, required this.category});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton()),
      body: FutureBuilder<List<ServiceItem>>(
        future: repo.servicesFor(category.id),
        builder: (context, snap) {
          final items = snap.data ?? const <ServiceItem>[];
          return ListView(children: [
            SizedBox(
              height: 170,
              child: Stack(fit: StackFit.expand, children: [
                Image.asset(category.imagePath, fit: BoxFit.cover, alignment: photoAlignment(category.imagePath),
                    errorBuilder: (_, __, ___) => Container(
                        decoration: const BoxDecoration(
                            gradient: LinearGradient(colors: [Brand.primary, Brand.medicalBlue])),
                        child: Icon(category.icon, color: Colors.white, size: 56))),
                _scrim,
                Positioned(
                  bottom: 14, right: 16, left: 16,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(category.name(ar),
                        style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(category.desc(ar),
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  ]),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: !snap.hasData && !snap.hasError ? const SkeletonCards() : Column(children: [
                if (category.id == 'carehome') const _CareHomeMedical(),
                for (final s in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        if (category.id == 'equipment' && s.id == 'q1') {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const ShowroomScreen()));
                          return;
                        }
                        if (category.id == 'equipment' && s.id == 'q2') {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const RentalScreen()));
                          return;
                        }
                        Navigator.push(context,
                            MaterialPageRoute(builder: (_) => ServiceDetailScreen(repo: repo, service: s, category: category)));
                      },
                      child: Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          AspectRatio(
                            aspectRatio: 2.1,
                            child: Stack(fit: StackFit.expand, children: [
                              Image.asset(s.imagePath ?? category.imagePath, fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(color: Brand.softBlue,
                                      child: Icon(category.icon, color: Brand.primary, size: 40))),
                              _scrim,
                              if (_illustrationAssets.contains(s.imagePath))
                                const Positioned(top: 10, right: 10, child: _IllustrationTag()),
                              Positioned(
                                bottom: 10, right: 14, left: 14,
                                child: Text(s.name(ar),
                                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                              ),
                            ]),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Text(s.desc(ar),
                                style: TextStyle(color: Brand.subtext(context), height: 1.5, fontSize: 13.5)),
                          ),
                        ]),
                      ),
                    ),
                  ),
                if (category.id == 'carehome') const _CareHomeGallery(),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

class ServiceDetailScreen extends StatelessWidget {
  final CareRepository repo;
  final ServiceItem service;
  final ServiceCategory category;
  const ServiceDetailScreen({super.key, required this.repo, required this.service, required this.category});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: TAppBar(leading: const BackButton()),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
          height: 180,
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(service.imagePath ?? category.imagePath, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                    decoration: const BoxDecoration(
                        gradient: LinearGradient(colors: [Brand.primary, Brand.medicalBlue])),
                    child: Icon(category.icon, color: Colors.white, size: 56))),
            _scrim,
            if (_illustrationAssets.contains(service.imagePath))
              const Positioned(top: 12, right: 12, child: _IllustrationTag()),
            Positioned(
              bottom: 14, right: 16, left: 16,
              child: Text(service.name(ar),
                  style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
            ),
          ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(service.desc(ar), style: TextStyle(color: Brand.subtext(context), height: 1.6, fontSize: 14.5)),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () async {
                if (isCareService(service.id)) {
                  final g = await askCaregiverGender(context);
                  if (g == null || !context.mounted) return;
                  careGender.value = g;
                }
                startOrder(context, service.name(ar), serviceId: service.id);
              },
              icon: const Icon(Icons.send),
              label: Text(i18n.t('order_now')),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ar ? 'إزاي بتتم؟' : 'How it works',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  _step('١', ar ? 'ابعت طلبك بالعنوان والحالة' : 'Send your request with address and condition'),
                  _step('٢', ar ? 'نراجعه ونبعتلك السعر والميعاد' : 'We review it and send the price and appointment'),
                  _step('٣', ar ? 'وافق، وادفع كاش عند الزيارة أو أونلاين' : 'Approve, then pay cash at the visit or online'),
                ]),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Care home: the medical service is the same in every room type, so it is shown once, above the room cards.
class _CareHomeMedical extends StatelessWidget {
  const _CareHomeMedical();
  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final points = ar
        ? const ['متابعة تمريضية على مدار الساعة', 'زيارة الطبيب ومتابعة الأدوية', 'قياس العلامات الحيوية وتسجيلها']
        : const ['Round-the-clock nursing follow-up', 'Doctor visits and medication follow-up', 'Vital signs checked and recorded'];
    // The card is light in light mode and a deep navy in dark mode, and every line gets an
    // explicit colour: the theme's default white text on the pale card was unreadable.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = dark ? const Color(0xFF152B45) : Brand.softBlue;
    final bodyColor = dark ? Colors.white : const Color(0xFF12263F);
    final headColor = dark ? const Color(0xFF8CC4FF) : Brand.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Container(
        key: const ValueKey('carehome_medical'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: dark ? const Color(0xFF2B4A70) : const Color(0xFFCFE3FA)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.medical_services, color: headColor, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(ar ? 'الخدمة الطبية (في كل الغرف)' : 'Medical service (all rooms)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: headColor)),
            ),
          ]),
          const SizedBox(height: 8),
          for (final p in points)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Icon(Icons.check_circle, size: 16, color: headColor),
                const SizedBox(width: 8),
                Expanded(child: Text(p, style: TextStyle(fontSize: 13.5, color: bodyColor, height: 1.4))),
              ]),
            ),
          const SizedBox(height: 10),
          Text(ar ? 'اختار نوع الغرفة:' : 'Choose a room type:',
              style: TextStyle(fontSize: 12.5, color: dark ? Colors.white70 : Brand.subtext(context))),
        ]),
      ),
    );
  }
}
