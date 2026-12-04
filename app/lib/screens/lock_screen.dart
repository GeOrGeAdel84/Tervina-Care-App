import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../data/biometric_auth.dart';
import '../data/saved_session.dart';
import '../i18n.dart';
import '../session.dart';

/// Shows the app, or a fingerprint gate in front of it when the user turned the lock on and a
/// session came back from the keystore. Nothing else changes: with the switch off, or on a
/// phone without a fingerprint reader, the app opens straight away as it always did.
class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate({super.key, required this.child});
  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> {
  late bool _locked = lockOnStart;

  @override
  Widget build(BuildContext context) {
    if (!_locked) return widget.child;
    return LockView(onUnlocked: () {
      lockOnStart = false;
      setState(() => _locked = false);
    });
  }
}

class LockView extends StatefulWidget {
  final VoidCallback onUnlocked;
  const LockView({super.key, required this.onUnlocked});
  @override
  State<LockView> createState() => _LockViewState();
}

class _LockViewState extends State<LockView> {
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    if (_busy) return;
    final ar = i18n.isAr;
    setState(() {
      _busy = true;
      _message = null;
    });
    final ok = await askBiometric(ar ? 'افتح تيرفينا ببصمة إصبعك' : 'Unlock Tervina with your fingerprint');
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _busy = false;
      _message = ar ? 'مقدرناش نتأكد من البصمة. جرّب تاني أو سجّل الدخول من جديد.' : 'We could not confirm it. Try again, or sign in again.';
    });
  }

  void _signOut() {
    // session.logout() drops the token in memory and asks the keystore to forget it in the
    // background; the gate must not wait on the keystore to let the user back in.
    session.logout();
    widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset(dark ? Brand.logoAssetGold : Brand.logoAsset, width: 96, height: 96, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(Icons.lock_rounded, size: 64, color: Brand.accent(context))),
                ),
                const SizedBox(height: 20),
                Text(ar ? 'التطبيق مقفول' : 'App locked',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.heading(context))),
                const SizedBox(height: 8),
                Text(
                    ar ? 'افتح ببصمة إصبعك أو بباسورد الموبايل عشان ترجع لجلستك.' : 'Unlock with your fingerprint or your phone passcode to get back to your session.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Brand.subtext(context), height: 1.6)),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const ValueKey('unlockButton'),
                    onPressed: _busy ? null : _unlock,
                    icon: const Icon(Icons.fingerprint),
                    label: Text(_busy ? (ar ? 'بنحاول…' : 'Checking…') : (ar ? 'افتح بالبصمة' : 'Unlock')),
                  ),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(_message!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.redAccent, height: 1.5)),
                ],
                const SizedBox(height: 8),
                TextButton(
                  key: const ValueKey('lockSignOut'),
                  onPressed: _signOut,
                  child: Text(ar ? 'تسجيل الخروج' : 'Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
