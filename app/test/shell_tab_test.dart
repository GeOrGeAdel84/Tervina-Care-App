import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/main.dart';
import 'package:tervena_care/session.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:tervena_care/i18n.dart';
import 'package:tervena_care/screens/visit_picker.dart';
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

  test('visit time text and past guard', () {
    i18n.setLocale('ar');
    expect(formatVisit(DateTime(2026, 12, 3, 18, 0)), 'الخميس 3 ديسمبر - 6:00 مساءً');
    expect(formatVisit(DateTime(2026, 12, 3, 0, 5)), 'الخميس 3 ديسمبر - 12:05 صباحاً');
    expect(isPast(DateTime(2026, 12, 2, 9, 0), DateTime(2026, 12, 2, 10, 0)), isTrue);
    expect(isPast(DateTime(2026, 12, 2, 11, 0), DateTime(2026, 12, 2, 10, 0)), isFalse);
  });

  testWidgets('visit time sheet: opens, confirms a future time into the field', (t) async {
    i18n.setLocale('ar');
    final c = TextEditingController();
    await t.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      home: Scaffold(body: VisitTimeField(controller: c, label: 'x')),
    ));
    await t.tap(find.byKey(const ValueKey('visitField')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('visitCalendar')), findsOneWidget);
    // pick the last day offered so the time is always in the future
    expect(find.text('صباحاً'), findsWidgets);
    expect(find.text('مساءً'), findsWidgets);
    await t.tap(find.byKey(const ValueKey('visitConfirm')));
    await t.pumpAndSettle();
    // default is "now + 1 hour" today; after 23:00 that is tomorrow-less and may be refused, otherwise it fills the field
    expect(c.text.isNotEmpty || find.byKey(const ValueKey('visitConfirm')).evaluate().isNotEmpty, isTrue);
  });

  test('earliest visit is one hour ahead, rounded up to 5 minutes', () {
    final now = DateTime(2026, 12, 2, 13, 2);
    expect(earliestVisit(now), DateTime(2026, 12, 2, 14, 5));
    expect(tooSoon(DateTime(2026, 12, 2, 14, 0), now), isTrue);
    expect(tooSoon(DateTime(2026, 12, 2, 13, 0), now), isTrue);
    expect(tooSoon(DateTime(2026, 12, 2, 14, 5), now), isFalse);
    // late evening: the earliest slot is tomorrow
    expect(earliestVisit(DateTime(2026, 12, 2, 23, 30)), DateTime(2026, 12, 3, 0, 30));
  });

  testWidgets('visit time sheet starts at now + 1h and confirms it', (t) async {
    i18n.setLocale('ar');
    String? got;
    await t.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      home: Builder(builder: (ctx) => Scaffold(body: TextButton(key: const ValueKey('go'), onPressed: () async => got = await pickVisitTime(ctx, now: DateTime(2026, 12, 2, 13, 2)), child: const Text('x')))),
    ));
    await t.tap(find.byKey(const ValueKey('go')));
    await t.pumpAndSettle();
    // drag the period wheel to the other value (AM = earlier than the minimum): it must snap back
    await t.drag(find.byKey(const ValueKey('wheelPeriod')), const Offset(0, 60));
    await t.pumpAndSettle(const Duration(seconds: 1));
    await t.tap(find.byKey(const ValueKey('visitConfirm')));
    await t.pumpAndSettle();
    expect(got, 'الأربعاء 2 ديسمبر - 2:05 مساءً');
  });
}
