import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/data/services_layout.dart';
import 'package:tervena_care/i18n.dart';
import 'package:tervena_care/screens/browse.dart';
import 'package:tervena_care/screens/services_layout_screen.dart';
import 'package:tervena_care/session.dart';
import 'package:tervena_care/theme.dart';

Widget app(Widget home) {
  i18n.setLocale('ar');
  return MaterialApp(
    locale: i18n.locale,
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
    theme: AppTheme.light(),
    home: home,
  );
}

void main() {
  final repo = MockCareRepository();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    session.logout();
    servicesLayout.value = ServicesLayout.orbit;
  });
  tearDown(() => servicesLayout.value = defaultServicesLayout);

  test('default layout is classic', () => expect(defaultServicesLayout, ServicesLayout.classic));

  testWidgets('orbit: hub shows the first service, a drag turns the ring and snaps', (t) async {
    t.view.physicalSize = const Size(600, 1000);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(app(Scaffold(body: HomeScreen(repo: repo))));
    await t.pumpAndSettle();
    final first = MockCareRepository.categoriesSeed;
    expect(find.text(first[0].nameAr), findsWidgets);
    expect((t.widget(find.byKey(const ValueKey('orbitName'))) as Text).data, first[0].nameAr);
    // Drag the right side of the ring downwards: the ring turns and a different service lands on top.
    final hub = t.getCenter(find.byKey(const ValueKey('orbitHub')));
    await t.dragFrom(hub + const Offset(140, 0), const Offset(0, -90));
    await t.pumpAndSettle();
    final name = (t.widget(find.byKey(const ValueKey('orbitName'))) as Text).data;
    expect(name, isNot(first[0].nameAr));
    expect(first.map((c) => c.nameAr), contains(name));
    // Open: the pager shows that service, and swiping moves to another one.
    await t.tap(find.byKey(const ValueKey('orbitOpen')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('servicePager')), findsOneWidget);
    await t.fling(find.byKey(const ValueKey('servicePager')), const Offset(-300, 0), 1500);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('servicePager')), findsOneWidget);
  });

  testWidgets('picker: choosing a style changes the notifier', (t) async {
    servicesLayout.value = ServicesLayout.classic;
    await t.pumpWidget(app(const ServicesLayoutScreen()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('layout_orbit')));
    await t.pumpAndSettle();
    expect(servicesLayout.value, ServicesLayout.orbit);
    await t.tap(find.byKey(const ValueKey('layout_classic')));
    await t.pumpAndSettle();
    expect(servicesLayout.value, ServicesLayout.classic);
  });
}
