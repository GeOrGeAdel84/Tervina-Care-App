import 'screens/home_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'config/api_config.dart';
import 'data/repository.dart';
import 'data/saved_session.dart';
import 'data/biometric_auth.dart';
import 'data/push.dart';
import 'data/services_layout.dart';
import 'i18n.dart';
import 'session.dart';
import 'screens/lock_screen.dart';
import 'screens/browse.dart';
import 'screens/account.dart';
import 'screens/flow.dart';
import 'screens/admin.dart';
import 'screens/admin_home.dart';
import 'data/staff.dart';
import 'preview.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  appRepo = useRealApi ? ApiCareRepository(apiBaseUrl) : MockCareRepository();
  await restoreSavedSessions(); // staff or customer: back in without retyping if the saved session is still valid
  lockOnStart = restoredFromStorage && await biometricLockEnabled() && await biometricAvailable();
  await loadServicesLayout(); // the customer's chosen home layout (Classic unless changed)
  await initPush(); // Android system notifications; no-op unless the Firebase values are passed at build time
  runApp(TervenaApp(repo: appRepo));
}

class TervenaApp extends StatelessWidget {
  final CareRepository? repo;
  const TervenaApp({super.key, this.repo});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: i18n,
      builder: (context, _) => MaterialApp(
        title: 'Tervena Home Care',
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
        themeMode: i18n.themeMode,
        home: LockGate(child: PreviewGate(child: MainShell(repo: repo ?? MockCareRepository()))),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  final CareRepository repo;
  const MainShell({super.key, required this.repo});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) => ValueListenableBuilder<int>(
          valueListenable: shellTab,
          builder: (context, index, _) => _shell(context, index),
        ),
      );

  Widget _shell(BuildContext context, int index) {
    final staff = session.isAdmin;
    final ar = i18n.isAr;
    final titles = [i18n.t('home'), staff ? (ar ? 'إدارة الطلبات' : 'Order management') : i18n.t('my_requests'), i18n.t('more')];
    final Widget ordersTab = !staff
        ? MyRequestsScreen(repo: widget.repo)
        : session.can(Perm.orders)
            ? const AdminDashboardScreen(embedded: true)
            : Center(child: Text(ar ? 'ليس لديك صلاحية إدارة الطلبات' : 'You do not have the order management permission'));
    final pages = [
      staff ? const AdminHomeScreen() : HomeScreen(repo: widget.repo),
      ordersTab,
      const MoreScreen(),
    ];
    return Scaffold(
      appBar: index == 0 || (staff && index == 1 && session.can(Perm.orders))
          ? null
          : TAppBar(title: Text(titles[index])),
      body: SafeArea(child: pages[index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => shellTab.value = i,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: i18n.t('home')),
          NavigationDestination(
              icon: Icon(staff ? Icons.list_alt_outlined : Icons.receipt_long_outlined),
              selectedIcon: Icon(staff ? Icons.list_alt : Icons.receipt_long),
              label: titles[1]),
          NavigationDestination(icon: const Icon(Icons.more_horiz), selectedIcon: const Icon(Icons.more), label: i18n.t('more')),
        ],
      ),
    );
  }
}
