import 'dart:async';
import 'package:flutter/material.dart';
import 'config/brand.dart';

/// Design-preview build: BUILD_EPOCH (unix seconds) is passed at build time
/// with --dart-define. After [previewHours] the app shows [ExpiredScreen].
/// A value of 0 (normal dev runs) means no expiry. Nothing is collected or stored.
const int buildEpoch = int.fromEnvironment('BUILD_EPOCH', defaultValue: 0);
const int previewHours = 24;

bool previewExpired([DateTime? now]) {
  if (buildEpoch == 0) return false;
  final expiry = DateTime.fromMillisecondsSinceEpoch(buildEpoch * 1000).add(const Duration(hours: previewHours));
  return (now ?? DateTime.now()).isAfter(expiry);
}

class PreviewGate extends StatefulWidget {
  final Widget child;
  const PreviewGate({super.key, required this.child});
  @override
  State<PreviewGate> createState() => _PreviewGateState();
}

class _PreviewGateState extends State<PreviewGate> with WidgetsBindingObserver {
  Timer? _t;
  bool _expired = previewExpired();
  void _check() {
    final e = previewExpired();
    if (e != _expired) setState(() => _expired = e);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _t = Timer.periodic(const Duration(seconds: 30), (_) => _check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  @override
  void dispose() {
    _t?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _expired ? const ExpiredScreen() : widget.child;
}

class ExpiredScreen extends StatelessWidget {
  const ExpiredScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Image.asset(Brand.logoAsset, height: 96),
              const SizedBox(height: 24),
              Icon(Icons.hourglass_bottom, size: 40, color: Brand.accent(context)),
              const SizedBox(height: 12),
              const Text('انتهت صلاحية نسخة المعاينة',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text('هذه النسخة للعرض فقط وكانت صالحة ٢٤ ساعة. تواصل معنا للحصول على نسخة جديدة.',
                  textAlign: TextAlign.center, style: TextStyle(height: 1.6)),
              const SizedBox(height: 16),
              const Text('This preview has expired. It was for viewing only and valid for 24 hours. Contact us for a new version.',
                  textAlign: TextAlign.center, style: TextStyle(height: 1.5, fontSize: 13)),
              const SizedBox(height: 20),
              Text('${Brand.phonePrimary}  |  ${Brand.phoneSecondary}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontWeight: FontWeight.w700, color: Brand.accent(context))),
            ]),
          ),
        ),
      ),
    );
  }
}
