import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/i18n.dart';
import 'package:tervena_care/screens/browse.dart';
import 'package:tervena_care/screens/rental.dart';
import 'package:tervena_care/screens/showroom.dart';
import 'package:tervena_care/theme.dart';

/// Previews for the Dec 5 change list. Run with --update-goldens to write the PNGs:
///   flutter test test/previews_test.dart --update-goldens
Future<void> loadFonts() async {
  final loader = FontLoader('Tajawal');
  for (final w in ['Regular', 'Medium', 'Bold', 'ExtraBold']) {
    loader.addFont(rootBundle.load('assets/fonts/Tajawal-$w.ttf'));
  }
  await loader.load();
  final icons = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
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

Future<void> shot(WidgetTester tester, String name, Widget child, {bool dark = false, double h = 844}) async {
  tester.view.physicalSize = Size(390, h);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    await tester.pumpWidget(wrap(child, dark: dark));
    await Future.delayed(const Duration(milliseconds: 150));
    final ctx = tester.element(find.byType(Scaffold).first);
    await precacheImage(const AssetImage('assets/images/logo_mark.png'), ctx);
    for (final dir in ['assets/images/ai', 'assets/images/carehome']) {
      for (final f in Directory(dir).listSync().whereType<File>().where((f) => f.path.endsWith('.jpg') || f.path.endsWith('.png'))) {
        await precacheImage(AssetImage(f.path), ctx);
      }
    }
    await tester.pump();
  });
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  final repo = MockCareRepository();
  ServiceCategory cat(String id) =>
      [...MockCareRepository.categoriesSeed, ...MockCareRepository.subcategoriesSeed].firstWhere((c) => c.id == id);
  ServiceItem svc(String id) => MockCareRepository.servicesSeed.firstWhere((s) => s.id == id);

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });

  testWidgets('home light', (t) async => shot(t, 'preview_home_light', Scaffold(body: HomeScreen(repo: repo)), h: 1500));
  testWidgets('home dark', (t) async => shot(t, 'preview_home_dark', Scaffold(body: HomeScreen(repo: repo)), h: 1500, dark: true));

  testWidgets('care home dark', (t) async =>
      shot(t, 'preview_carehome_dark', CategoryScreen(repo: repo, category: cat('carehome')), h: 1700, dark: true));
  testWidgets('care home light', (t) async =>
      shot(t, 'preview_carehome_light', CategoryScreen(repo: repo, category: cat('carehome')), h: 1700));

  testWidgets('consultant list', (t) async =>
      shot(t, 'preview_consultants', CategoryScreen(repo: repo, category: cat('visit_consultant')), h: 2600));

  testWidgets('radiology', (t) async =>
      shot(t, 'preview_radiology', CategoryScreen(repo: repo, category: cat('radiology')), h: 1100));
  testWidgets('lab', (t) async => shot(t, 'preview_lab', CategoryScreen(repo: repo, category: cat('lab')), h: 900));
  testWidgets('home exams', (t) async =>
      shot(t, 'preview_homeexams', CategoryScreen(repo: repo, category: cat('homeexams')), h: 1000));
  testWidgets('physio choices', (t) async =>
      shot(t, 'preview_physio', SubCategoryScreen(repo: repo, category: cat('physio')), h: 1000));
  testWidgets('care team list', (t) async =>
      shot(t, 'preview_careteam', SubCategoryScreen(repo: repo, category: cat('careteam')), h: 1400));
  testWidgets('equipment', (t) async =>
      shot(t, 'preview_equipment', CategoryScreen(repo: repo, category: cat('equipment')), h: 900));
  testWidgets('double room', (t) async => shot(
      t, 'preview_double_room', ServiceDetailScreen(repo: repo, service: svc('ch2'), category: cat('carehome')), h: 900));
  testWidgets('ambulance', (t) async => shot(
      t, 'preview_ambulance', ServiceDetailScreen(repo: repo, service: svc('amb1'), category: cat('ambulance')), h: 1000));

  testWidgets('showroom', (t) async => shot(t, 'preview_showroom', const ShowroomScreen(), h: 1500));
  testWidgets('rental', (t) async => shot(t, 'preview_rental', const RentalScreen(), h: 1700));

  testWidgets('care team steps', (t) async {
    t.view.physicalSize = const Size(390, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await t.pumpWidget(wrap(SubCategoryScreen(repo: repo, category: cat('careteam'))));
      await Future.delayed(const Duration(milliseconds: 150));
    });
    await t.pump();
    await t.tap(find.byKey(const ValueKey('sub_care_nurse')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/preview_care_gender.png'));
    await t.tap(find.byKey(const ValueKey('gender_male')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/preview_care_shift.png'));
    await t.tap(find.byKey(const ValueKey('shift_visit')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/preview_care_services.png'));
  });
}
