import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/main.dart';
import 'package:tervena_care/session.dart';
import 'package:tervena_care/screens/home_button.dart';

void main() {
  testWidgets('setting shellTab to 0 (after sign in) switches the shell to Home', (t) async {
    await t.pumpWidget(MaterialApp(home: MainShell(repo: MockCareRepository())));
    shellTab.value = 2;
    await t.pump();
    expect(find.byType(AppBar), findsOneWidget); // More tab has an app bar, Home does not
    shellTab.value = 0;
    await t.pump();
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets('Home button on a pushed screen returns to Home', (t) async {
    await t.pumpWidget(MaterialApp(home: MainShell(repo: MockCareRepository())));
    shellTab.value = 2;
    await t.pump();
    final ctx = t.element(find.byType(MainShell));
    Navigator.push(ctx, MaterialPageRoute(builder: (_) => Scaffold(appBar: const TAppBar(title: Text('x')))));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('homeButton')));
    await t.pumpAndSettle();
    expect(find.text('x'), findsNothing);
    expect(shellTab.value, 0);
  });

  testWidgets('customer avatar on Home: hidden for guest, shown for customer, opens More', (t) async {
    session.role = Role.guest;
    await t.pumpWidget(MaterialApp(home: MainShell(repo: MockCareRepository())));
    shellTab.value = 0;
    await t.pump();
    expect(find.byKey(const ValueKey('homeAvatar')), findsNothing);
    session.role = Role.patient;
    session.notifyListeners();
    await t.pump();
    expect(find.byKey(const ValueKey('homeAvatar')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('homeAvatar')));
    await t.pump();
    expect(shellTab.value, 2);
    session.role = Role.guest;
  });
}
