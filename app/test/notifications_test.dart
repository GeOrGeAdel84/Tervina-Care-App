import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/notifications.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/data/staff.dart';
import 'package:tervena_care/main.dart';
import 'package:tervena_care/screens/admin.dart';
import 'package:tervena_care/screens/notifications.dart';
import 'package:tervena_care/session.dart';

void main() {
  testWidgets('admin: bell shows unread count, list opens, tap opens the order and marks it read', (t) async {
    session.logout();
    session.loginStaff(staffUsers.first);
    shellTab.value = 0;
    await t.binding.setSurfaceSize(const Size(420, 900));
    await t.pumpWidget(TervenaApp(repo: MockCareRepository()));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('notifBell')), findsOneWidget);
    expect(find.text('2'), findsWidgets);
    await t.tap(find.byKey(const ValueKey('notifBell')));
    await t.pumpAndSettle();
    expect(find.text('طلب جديد A-1043'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('notif_1')));
    await t.pumpAndSettle();
    expect(find.byType(AdminOrderScreen), findsOneWidget);
    expect(notifs.unread, 1);
    await t.binding.setSurfaceSize(null);
    session.logout();
  });

  testWidgets('customer: bell hidden for guest, visible after sign in', (t) async {
    session.logout();
    shellTab.value = 0;
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: NotificationBell())));
    expect(find.byKey(const ValueKey('notifBell')), findsNothing);
    session.loginPatient(fullName: 'مريم', phoneNumber: '01000000000');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('notifBell')), findsOneWidget);
    expect(notifs.unread, 1);
    session.logout();
  });
}
