import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/main.dart';
import 'package:tervena_care/session.dart';
import 'package:tervena_care/data/staff.dart';
import 'package:tervena_care/screens/admin_services.dart';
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

  testWidgets('staff: admin home shortcuts follow permissions and can be reopened from the Home icon', (t) async {
    t.view.physicalSize = const Size(600, 1600);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    session.loginStaff(findStaff('ahmed', '123456')!); // orders + change status only
    shellTab.value = 0;
    await t.pumpWidget(MaterialApp(home: MainShell(repo: MockCareRepository())));
    await t.pump();
    expect(find.byKey(const ValueKey('shortcut_orders')), findsOneWidget);
    expect(find.byKey(const ValueKey('shortcut_customers')), findsNothing);
    expect(find.byKey(const ValueKey('shortcut_services')), findsNothing);
    expect(find.byKey(const ValueKey('shortcut_users')), findsNothing);
    
    session.loginStaff(findStaff('admin', '123456')!);
    await t.pump();
    for (var round = 0; round < 2; round++) {
      await t.tap(find.byKey(const ValueKey('shortcut_services')));
      await t.pumpAndSettle();
      expect(find.byType(ServicePricesScreen), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('homeButton')));
      await t.pumpAndSettle();
      expect(find.byType(ServicePricesScreen), findsNothing);
      expect(find.byKey(const ValueKey('shortcut_users')), findsOneWidget);
    }
    await t.tap(find.byKey(const ValueKey('shortcut_orders')));
    await t.pumpAndSettle();
    expect(shellTab.value, 1);
    
    session.logout();
  });
}
