import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/saved_session.dart';
import 'package:tervena_care/screens/lock_screen.dart';

/// The fingerprint gate must never trap the user: it either shows the app, or offers the
/// sign-out way back. These run without any plugin, which is the "phone cannot do biometrics"
/// case, so they also cover the app opening straight away.
void main() {
  testWidgets('the lock hides the app until the user gets through or signs out', (t) async {
    lockOnStart = true;
    await t.pumpWidget(const MaterialApp(home: LockGate(child: Text('HOME'))));
    await t.pumpAndSettle();

    expect(find.text('HOME'), findsNothing);
    expect(find.byKey(const ValueKey('unlockButton')), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('lockSignOut')));
    await t.pumpAndSettle();

    expect(find.text('HOME'), findsOneWidget);
    expect(lockOnStart, isFalse);
  });

  testWidgets('with the switch off the app opens immediately', (t) async {
    lockOnStart = false;
    await t.pumpWidget(const MaterialApp(home: LockGate(child: Text('HOME'))));
    await t.pumpAndSettle();

    expect(find.text('HOME'), findsOneWidget);
  });
}
