import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/i18n.dart';
import 'package:tervena_care/main.dart';
import 'package:tervena_care/screens/browse.dart';
import 'package:tervena_care/screens/flow.dart';
import 'package:tervena_care/theme.dart';

Future<void> loadFonts() async {
  final loader = FontLoader('Tajawal');
  for (final w in ['Regular', 'Medium', 'Bold', 'ExtraBold']) {
    loader.addFont(rootBundle.load('assets/fonts/Tajawal-$w.ttf'));
  }
  await loader.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

Widget wrap(Widget child, {bool dark = false}) {
  i18n.setLocale('ar');
  i18n.setDark(dark);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: i18n.locale,
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    home: child,
  );
}

Future<void> shot(WidgetTester tester, String name, Widget child, {bool dark = false}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    await tester.pumpWidget(wrap(child, dark: dark));
    await Future.delayed(const Duration(milliseconds: 100));
    final ctx = tester.element(find.byType(Scaffold).first);
    await precacheImage(const AssetImage('assets/images/logo_mark.png'), ctx);
    for (final s in ['nursing', 'elderly', 'followup', 'wounds', 'vitals']) {
      await precacheImage(AssetImage('assets/images/services/$s.jpg'), ctx);
    }
    await tester.pump();
  });
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  final repo = MockCareRepository();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });

  testWidgets('home light', (t) async => shot(t, 'home_light', MainShell(repo: repo)));
  testWidgets('home dark', (t) async => shot(t, 'home_dark', MainShell(repo: repo), dark: true));
  testWidgets('category', (t) async => shot(t, 'category',
      CategoryScreen(repo: repo, category: MockCareRepository.categoriesSeed.first)));
  testWidgets('service detail', (t) async => shot(t, 'service_detail',
      ServiceDetailScreen(repo: repo, service: MockCareRepository.servicesSeed.first, category: MockCareRepository.categoriesSeed.first)));
  testWidgets('request form', (t) async => shot(t, 'request_form', const RequestFormScreen()));
  testWidgets('login', (t) async => shot(t, 'login', const LoginScreen()));
  testWidgets('my requests', (t) async {
    i18n.setLocale('ar');
    await shot(t, 'my_requests', Scaffold(appBar: AppBar(title: Text(i18n.t('my_requests'))), body: MyRequestsScreen(repo: repo)));
  });
  testWidgets('request detail', (t) async => shot(t, 'request_detail',
      RequestDetailScreen(request: MockCareRepository.requestsSeed.first)));
  testWidgets('more', (t) async => shot(t, 'more', const Scaffold(body: MoreScreen())));
}
