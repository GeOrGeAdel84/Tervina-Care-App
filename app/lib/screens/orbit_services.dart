import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/brand.dart';
import '../data/repository.dart';
import '../i18n.dart';
import 'browse.dart';

/// "Orbit" home layout: the services sit on a ring that turns under the finger like a
/// watch bezel. The service under the fixed marker at the top is the one shown in the hub.
/// On release the ring snaps so that exactly one service sits under the marker.
/// Takes the touch at once, so turning the ring never scrolls the home page by accident.
class _EagerPan extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class OrbitServices extends StatefulWidget {
  final CareRepository repo;
  final List<ServiceCategory> cats;
  const OrbitServices({super.key, required this.repo, required this.cats});
  @override
  State<OrbitServices> createState() => _OrbitServicesState();
}

class _OrbitServicesState extends State<OrbitServices> with SingleTickerProviderStateMixin {
  late final AnimationController _snap = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  double _rot = 0; // in slots: the item at index round(_rot) is under the marker
  double _from = 0, _to = 0;
  int _lastHub = 0;
  Offset _center = Offset.zero;
  Offset? _last;
  Offset _downAt = Offset.zero;
  double _moved = 0;

  int get _n => widget.cats.length;
  int _hubOf(double r) => ((r.round() % _n) + _n) % _n;

  @override
  void initState() {
    super.initState();
    _snap.addListener(() {
      final t = Curves.easeOutCubic.transform(_snap.value);
      _setRot(_from + (_to - _from) * t);
    });
  }

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  void _setRot(double r) {
    setState(() => _rot = r);
    final h = _hubOf(r);
    if (h != _lastHub) {
      _lastHub = h;
      HapticFeedback.selectionClick();
    }
  }

  void _animateTo(double target) {
    _from = _rot;
    _to = target;
    _snap.forward(from: 0);
  }

  double _angle(Offset p) => atan2(p.dy - _center.dy, p.dx - _center.dx);

  void _start(DragStartDetails d) {
    _snap.stop();
    _last = d.localPosition;
    _downAt = d.localPosition;
    _moved = 0;
  }

  void _update(DragUpdateDetails d) {
    final prev = _last;
    if (prev == null) return;
    var da = _angle(d.localPosition) - _angle(prev);
    if (da > pi) da -= 2 * pi;
    if (da < -pi) da += 2 * pi;
    _moved += (d.localPosition - prev).distance;
    _last = d.localPosition;
    // Finger clockwise: the items travel clockwise, so the item index under the marker falls.
    _setRot(_rot - da / (2 * pi / _n));
  }

  void _end(DragEndDetails d) {
    final p = _last;
    _last = null;
    if (_moved < 10) {
      _tapAt(_downAt);
      return;
    }
    var spin = 0.0; // slots per second, from the finger's speed around the centre
    if (p != null) {
      final r = p - _center;
      final len2 = r.dx * r.dx + r.dy * r.dy;
      if (len2 > 1) {
        final v = d.velocity.pixelsPerSecond;
        final angVel = (r.dx * v.dy - r.dy * v.dx) / len2; // rad/s, clockwise positive
        spin = -angVel / (2 * pi / _n);
      }
    }
    _animateTo((_rot + spin * 0.12).roundToDouble());
  }

  /// A touch that barely moved is a tap: on the hub it opens the service, on a ring item it
  /// turns the ring the short way round to put that item under the marker.
  void _tapAt(Offset p) {
    final size = min(_boxW, 400.0);
    final hubD = size * 0.50;
    if ((p - _center).distance <= hubD / 2) {
      _open();
      return;
    }
    final ringR = size * 0.375, step = 2 * pi / _n;
    for (var k = 0; k < _n; k++) {
      final a = -pi / 2 + (k - _rot) * step;
      final ic = _center + Offset(ringR * cos(a), ringR * sin(a));
      if ((p - ic).distance <= 36) {
        var diff = (k - _rot) % _n;
        if (diff > _n / 2) diff -= _n;
        _animateTo((_rot + diff).roundToDouble());
        return;
      }
    }
  }

  double _boxW = 360;

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hub = _hubOf(_rot);
    final c = widget.cats[hub];
    return LayoutBuilder(builder: (context, box) {
      _boxW = box.maxWidth;
      final size = min(box.maxWidth, 400.0);
      final cx = size / 2;
      final ringR = size * 0.375;
      final hubD = size * 0.50; // bigger than the first mockup (0.37)
      final step = 2 * pi / _n;
      _center = Offset(cx, cx + 26);
      return Column(children: [
        RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _EagerPan: GestureRecognizerFactoryWithHandlers<_EagerPan>(
              () => _EagerPan(),
              (g) => g
                ..onStart = _start
                ..onUpdate = _update
                ..onEnd = _end,
            ),
          },
          child: SizedBox(
            width: size,
            height: size + 26,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: cx - ringR, top: cx - ringR + 26,
                child: Container(
                  width: ringR * 2, height: ringR * 2,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Brand.medicalBlue.withValues(alpha: .35), width: 1.5)),
                ),
              ),
              Positioned(left: cx - 16, top: 0, child: const Icon(Icons.arrow_drop_down, size: 32, color: Brand.heartRed)),
              for (var k = 0; k < _n; k++) _item(k, cx, ringR, step),
              Positioned(
                left: cx - hubD / 2, top: cx - hubD / 2 + 26,
                child: KeyedSubtree(
                  key: const ValueKey('orbitHub'),
                  child: Container(
                    width: hubD, height: hubD,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Brand.accent(context), width: 4),
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 12)],
                    ),
                    child: ClipOval(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 160),
                        child: SizedBox.expand(
                          key: ValueKey(c.id),
                          child: Image.asset(c.imagePath, fit: BoxFit.cover, alignment: photoAlignment(c.imagePath),
                              errorBuilder: (_, __, ___) => Container(color: Brand.softBlue, child: Icon(c.icon, size: 48, color: Brand.primary))),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 4),
        Text(c.name(ar),
            key: const ValueKey('orbitName'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Brand.heading(context))),
        const SizedBox(height: 2),
        Text(c.desc(ar), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Brand.subtext(context))),
        const SizedBox(height: 12),
        FilledButton(
          key: const ValueKey('orbitOpen'),
          onPressed: _open,
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12)),
          child: Text(ar ? 'افتح' : 'Open', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        if (dark) const SizedBox(height: 0),
      ]);
    });
  }

  Widget _item(int k, double cx, double ringR, double step) {
    final a = -pi / 2 + (k - _rot) * step;
    final px = cx + ringR * cos(a), py = cx + ringR * sin(a);
    final near = cos(a + pi / 2).clamp(0.0, 1.0); // 1 at the marker
    final big = pow(near, 12).toDouble();
    final sz = 54 + 22 * big;
    final c = widget.cats[k];
    return Positioned(
      left: px - sz / 2, top: py - sz / 2 + 26,
      child: IgnorePointer(
        child: Container(
          width: sz, height: sz,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: big > .6 ? Brand.heartRed : Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
          ),
          child: ClipOval(
            child: Image.asset(c.imagePath, fit: BoxFit.cover, alignment: photoAlignment(c.imagePath),
                errorBuilder: (_, __, ___) => Container(color: Brand.softBlue, child: Icon(c.icon, color: Brand.primary))),
          ),
        ),
      ),
    );
  }

  void _open() {
    Navigator.push(context, MaterialPageRoute(
        builder: (_) => ServicePager(repo: widget.repo, cats: widget.cats, start: _hubOf(_rot))));
  }
}

/// The screen opened from the hub. Swiping sideways moves to the next or previous service
/// in the ring order, without going back to the ring. (The reading direction decides which
/// swipe is "next": right-to-left in Arabic.)
class ServicePager extends StatefulWidget {
  final CareRepository repo;
  final List<ServiceCategory> cats;
  final int start;
  const ServicePager({super.key, required this.repo, required this.cats, required this.start});
  @override
  State<ServicePager> createState() => _ServicePagerState();
}

class _ServicePagerState extends State<ServicePager> {
  late final PageController _pc = PageController(initialPage: widget.start);
  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      key: const ValueKey('servicePager'),
      controller: _pc,
      itemCount: widget.cats.length,
      itemBuilder: (_, i) => _CategoryPage(repo: widget.repo, category: widget.cats[i]),
    );
  }
}

class _CategoryPage extends StatefulWidget {
  final CareRepository repo;
  final ServiceCategory category;
  const _CategoryPage({required this.repo, required this.category});
  @override
  State<_CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<_CategoryPage> with AutomaticKeepAliveClientMixin {
  late final Future<List<ServiceItem>> _items =
      widget.category.hasChildren ? Future.value(const <ServiceItem>[]) : widget.repo.servicesFor(widget.category.id);
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.category.hasChildren) return SubCategoryScreen(repo: widget.repo, category: widget.category);
    return FutureBuilder<List<ServiceItem>>(
      future: _items,
      builder: (context, snap) {
        if (!snap.hasData) {
          return Scaffold(appBar: AppBar(leading: const BackButton()), body: const Center(child: CircularProgressIndicator()));
        }
        final items = snap.data!;
        return items.length == 1
            ? ServiceDetailScreen(repo: widget.repo, service: items.first, category: widget.category)
            : CategoryScreen(repo: widget.repo, category: widget.category);
      },
    );
  }
}
