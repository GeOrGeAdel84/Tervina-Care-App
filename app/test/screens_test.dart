import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tervena_care/data/repository.dart';
import 'package:tervena_care/i18n.dart';
import 'package:tervena_care/main.dart';
import 'package:tervena_care/screens/browse.dart';
import 'package:tervena_care/screens/flow.dart';
import 'package:tervena_care/screens/account.dart';
import 'package:tervena_care/session.dart';
import 'package:tervena_care/data/staff.dart';
import 'package:tervena_care/screens/admin_users.dart';
import 'package:tervena_care/preview.dart';
import 'package:tervena_care/screens/admin.dart';
import 'package:tervena_care/screens/admin_customers.dart';
import 'package:tervena_care/screens/location_map.dart';
import 'package:tervena_care/screens/admin_services.dart';
import 'package:tervena_care/screens/visit_picker.dart';
import 'package:tervena_care/data/addresses.dart';
import 'package:tervena_care/data/customers.dart';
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

Future<void> shot(WidgetTester tester, String name, Widget child, {bool dark = false, double h = 844}) async {
  tester.view.physicalSize = Size(390, h);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    await tester.pumpWidget(wrap(child, dark: dark));
    await Future.delayed(const Duration(milliseconds: 100));
    final ctx = tester.element(find.byType(Scaffold).first);
    await precacheImage(const AssetImage('assets/images/logo_mark.png'), ctx);
    for (final dir in ['assets/images/ai', 'assets/images/carehome']) {
      for (final f in Directory(dir).listSync().whereType<File>().where((f) => f.path.endsWith('.jpg'))) {
        await precacheImage(AssetImage(f.path), ctx);
      }
    }
    await tester.pump();
  });
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  mapTilesEnabled = false;
  setUp(() => session.loginStaff(staffUsers.first));
  final repo = MockCareRepository();
  ServiceCategory cat(String id) => MockCareRepository.categoriesSeed.firstWhere((c) => c.id == id);

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });

  testWidgets('staff users', (t) async => shot(t, 'staff_users', const StaffUsersScreen(), h: 900));
  testWidgets('staff users dark', (t) async => shot(t, 'staff_users_dark', const StaffUsersScreen(), h: 900, dark: true));
  testWidgets('staff edit', (t) async => shot(t, 'staff_edit', StaffEditScreen(user: staffUsers[1]), h: 1000));
  testWidgets('order limited', (t) async { session.loginStaff(staffUsers[2]); await shot(t, 'order_limited', AdminOrderScreen(order: mockOrders.firstWhere((o) => o.id == 'A-1040')), h: 2000); });
  testWidgets('signin', (t) async => shot(t, 'signin', const SignInScreen()));
  testWidgets('otp', (t) async => shot(t, 'otp', OtpScreen(phone: 'admin', onDone: () {})));
  testWidgets('register order', (t) async => shot(t, 'register_order', const RegisterToOrderScreen(serviceName: 'الحقن والمحاليل')));
  testWidgets('more guest', (t) async { session.logout(); await shot(t, 'more_guest', const Scaffold(body: MoreScreen()), h: 1000); });
  testWidgets('more logged in', (t) async { session.loginPatient(phoneNumber: '01012345678', fullName: 'محمد أحمد'); await shot(t, 'more_in', const Scaffold(body: MoreScreen()), h: 1000); session.logout(); });
  testWidgets('more admin male', (t) async { session.loginStaff(staffUsers[2]); await shot(t, 'more_admin_m', const Scaffold(body: MoreScreen()), h: 1000); session.logout(); });
  testWidgets('more admin2', (t) async { session.loginStaff(staffUsers[1]); await shot(t, 'more_admin2', const Scaffold(body: MoreScreen()), h: 1000); session.logout(); });
  testWidgets('admin dash', (t) async => shot(t, 'admin_dashboard', const AdminDashboardScreen()));
  testWidgets('admin dash dark', (t) async => shot(t, 'admin_dashboard_dark', const AdminDashboardScreen(), dark: true));
  testWidgets('admin order', (t) async => shot(t, 'admin_order', AdminOrderScreen(order: mockOrders.first), h: 2200));
  testWidgets('customers dashboard', (t) async => shot(t, 'customers_dashboard', const CustomersDashboardScreen(), h: 1500));
  testWidgets('customers list', (t) async => shot(t, 'customers_list', CustomersListScreen(title: 'كل العملاء', test: (_) => true), h: 1000));
  testWidgets('customer detail', (t) async {
    final c = (await t.runAsync(loadCustomers))!.firstWhere((c) => c.done > 0);
    await shot(t, 'customer_detail', CustomerDetailScreen(customer: c), h: 1700);
  });
  testWidgets('service prices', (t) async => shot(t, 'admin_service_prices', const ServicePricesScreen(), h: 1500));
  testWidgets('confirm without price asks for a price', (t) async {
    t.view.physicalSize = const Size(390, 2200);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final o = mockOrders.firstWhere((o) => o.id == 'A-1041');
    expect(o.price, isNull);
    expect(o.defaultPrice, isNull);
    await t.pumpWidget(wrap(AdminOrderScreen(order: o)));
    await t.pump();
    await t.tap(find.text('تأكيد الطلب'));
    await t.pump();
    expect(find.text('حدد سعر الخدمة قبل تأكيد الطلب'), findsOneWidget);
    expect(o.stage, Stage.fresh);
  });
  testWidgets('stats day', (t) async => shot(t, 'admin_stats', const AdminStatsScreen(), h: 1750));
  testWidgets('stats day dark', (t) async => shot(t, 'admin_stats_dark', const AdminStatsScreen(), dark: true, h: 1750));
  testWidgets('stats list', (t) async => shot(t, 'admin_stats_list', AdminOrdersListScreen(title: 'طلبات مكتملة', test: (o) => !o.cancelled && o.stage == Stage.done)));
  testWidgets('admin cancelled tab', (t) async => shot(t, 'admin_cancelled_tab', const AdminDashboardScreen(initialTab: 4)));
  testWidgets('admin refunds tab', (t) async => shot(t, 'admin_return_tab', const AdminDashboardScreen(initialTab: 5)));
  testWidgets('admin order cancelled paid', (t) async => shot(t, 'admin_order_cancelled', AdminOrderScreen(order: mockOrders.firstWhere((o) => o.id == 'A-1037')), h: 1200));
  testWidgets('admin cancel dialog open', (t) async {
    t.view.physicalSize = const Size(390, 2000);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(wrap(AdminOrderScreen(order: mockOrders.firstWhere((o) => o.id == 'A-1040'))));
    await t.tap(find.text('إلغاء الطلب'));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/admin_cancel_dialog.png'));
  });
  testWidgets('admin order paid', (t) async => shot(t, 'admin_order_paid', AdminOrderScreen(order: mockOrders.firstWhere((o) => o.id == 'A-1040')), h: 2000));
  testWidgets('admin order return requested', (t) async => shot(t, 'admin_order_refund', AdminOrderScreen(order: mockOrders.firstWhere((o) => o.id == 'A-1044')), h: 2000));
  testWidgets('admin cancel dialog', (t) async {
    await shot(t, 'admin_order_top', AdminOrderScreen(order: mockOrders.firstWhere((o) => o.id == 'A-1039')), h: 2000);
  });
  testWidgets('more admin', (t) async => shot(t, 'more_admin', const Scaffold(body: SafeArea(child: MoreScreen()))));
  testWidgets('expired', (t) async => shot(t, 'expired', const ExpiredScreen()));
  testWidgets('home tall light', (t) async { session.logout(); shellTab.value = 0; await shot(t, 'home_tall_light', MainShell(repo: repo), h: 1500); });
  testWidgets('home tall dark', (t) async { session.logout(); shellTab.value = 0; await shot(t, 'home_tall_dark', MainShell(repo: repo), dark: true, h: 1500); });
  testWidgets('specialists', (t) async => shot(t, 'cat_specialists', CategoryScreen(repo: repo, category: MockCareRepository.subcategoriesSeed[0]), h: 1500));
  testWidgets('consultants', (t) async => shot(t, 'cat_consultants', CategoryScreen(repo: repo, category: MockCareRepository.subcategoriesSeed[1]), h: 2000));
  testWidgets('carehome gallery', (t) async => shot(t, 'cat_carehome', CategoryScreen(repo: repo, category: cat('carehome')), h: 2450));
  testWidgets('carehome gallery viewer', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await t.pumpWidget(wrap(CategoryScreen(repo: repo, category: cat('carehome'))));
      await Future.delayed(const Duration(milliseconds: 100));
      final ctx = t.element(find.byType(Scaffold).first);
      for (final dir in ['assets/images/ai', 'assets/images/carehome']) {
        for (final f in Directory(dir).listSync().whereType<File>().where((f) => f.path.endsWith('.jpg'))) {
          await precacheImage(AssetImage(f.path), ctx);
        }
      }
      await t.pump();
      final hero = find.byWidgetPredicate((w) =>
          w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == 'assets/images/carehome/g1.jpg');
      await t.ensureVisible(hero.first);
      await t.pump();
      await t.tap(hero.first);
      await t.pumpAndSettle();
    });
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/cat_carehome_viewer.png'));
  });
  testWidgets('doctor visit types', (t) async => shot(t, 'visit_types', SubCategoryScreen(repo: repo, category: cat('visit'))));
  testWidgets('careteam cards', (t) async => shot(t, 'cat_careteam', SubCategoryScreen(repo: repo, category: cat('careteam')), h: 1500));
  testWidgets('radiology', (t) async => shot(t, 'cat_radiology', CategoryScreen(repo: repo, category: cat('radiology'))));
  testWidgets('homeexams', (t) async => shot(t, 'detail_homeexams',
      ServiceDetailScreen(repo: repo, service: MockCareRepository.servicesSeed.firstWhere((x) => x.id == 'x2'), category: cat('homeexams'))));
  testWidgets('equipment', (t) async => shot(t, 'cat_equipment', CategoryScreen(repo: repo, category: cat('equipment'))));
  testWidgets('lab detail', (t) async => shot(t, 'detail_lab',
      ServiceDetailScreen(repo: repo, service: MockCareRepository.servicesSeed.firstWhere((x) => x.id == 'l1'), category: cat('lab'))));
  testWidgets('visit sheet', (t) async {
    await shot(t, 'visit_field', Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: VisitTimeField(controller: TextEditingController(text: 'الخميس 3 ديسمبر - 6:00 مساءً'), label: 'ميعاد الزيارة المؤكد'))), dark: true, h: 860);
    await t.tap(find.byKey(const ValueKey('visitField')));
    await t.pumpAndSettle();
    // no golden: the sheet starts at the current time + 1 hour, so its pixels change every hour
    expect(find.byKey(const ValueKey('visitCalendar')), findsOneWidget);
  });
  testWidgets('request form with saved address + picker', (t) async {
    session.loginPatient(fullName: 'عميل 1', phoneNumber: '01222421375');
    addresses.items = [
      SavedAddress(id: 1, address: '1 شارع بديع خيري، مجموعة 60، مدينة القاهرة الجديدة', landmark: 'جنب الرحاب مول', floor: '4', apartment: '41', lat: 30.06474, lng: 31.48274, isDefault: true),
      SavedAddress(id: 2, address: 'شارع التسعين، التجمع الخامس', floor: '2', apartment: '7', lat: 30.0131, lng: 31.4086),
    ];
    await shot(t, 'request_form_saved_address', const RequestFormScreen(serviceName: 'شراء'), dark: true, h: 900);
    await t.tap(find.byKey(const ValueKey('changeAddress')));
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/address_picker.png'));
    session.logout();
  });
  testWidgets('about us', (t) async => shot(t, 'about_us', const AboutScreen(), dark: true, h: 900));
  testWidgets('admin home', (t) async {
    session.loginStaff(staffUsers.first);
    shellTab.value = 0;
    await shot(t, 'admin_home', MainShell(repo: repo), dark: true, h: 900);
    session.logout();
  });
  testWidgets('home light', (t) async { session.logout(); shellTab.value = 0; await shot(t, 'home_light', MainShell(repo: repo)); });
  testWidgets('home dark', (t) async { session.logout(); shellTab.value = 0; await shot(t, 'home_dark', MainShell(repo: repo), dark: true); });
  testWidgets('category', (t) async => shot(t, 'category',
      CategoryScreen(repo: repo, category: MockCareRepository.subcategoriesSeed.firstWhere((c) => c.id == 'care_nurse'))));
  testWidgets('service detail', (t) async => shot(t, 'service_detail',
      ServiceDetailScreen(repo: repo, service: MockCareRepository.servicesSeed.first, category: MockCareRepository.subcategoriesSeed.firstWhere((c) => c.id == 'care_nurse'))));
  testWidgets('request form', (t) async => shot(t, 'request_form', const RequestFormScreen()));
    testWidgets('my requests', (t) async {
    i18n.setLocale('ar');
    await shot(t, 'my_requests', Scaffold(appBar: AppBar(title: Text(i18n.t('my_requests'))), body: MyRequestsScreen(repo: repo)));
  });
  testWidgets('request detail', (t) async => shot(t, 'request_detail',
      RequestDetailScreen(request: MockCareRepository.requestsSeed.first)));
  testWidgets('request detail review', (t) async => shot(t, 'request_detail_review', RequestDetailScreen(request: MockCareRepository.requestsSeed[1]), h: 900, dark: true));
  testWidgets('more', (t) async => shot(t, 'more', const Scaffold(body: MoreScreen())));
}

