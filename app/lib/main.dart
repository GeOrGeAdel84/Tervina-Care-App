import 'screens/home_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'config/api_config.dart';
import 'data/repository.dart';
import 'i18n.dart';
import 'session.dart';
import 'screens/browse.dart';
import 'screens/account.dart';
import 'screens/flow.dart';
import 'preview.dart';
import 'theme.dart';

void main() {
  appRepo = useRealApi ? ApiCareRepository(apiBaseUrl) : MockCareRepository();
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
        home: PreviewGate(child: MainShell(repo: repo ?? MockCareRepository())),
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
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: shellTab,
        builder: (context, index, _) => _shell(context, index),
      );

  Widget _shell(BuildContext context, int index) {
    final titles = [i18n.t('home'), i18n.t('my_requests'), i18n.t('more')];
    final pages = [
      HomeScreen(repo: widget.repo),
      MyRequestsScreen(repo: widget.repo),
      const MoreScreen(),
    ];
    return Scaffold(
      appBar: index == 0
          ? null
          : TAppBar(title: Text(titles[index])),
      body: SafeArea(child: pages[index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => shellTab.value = i,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: i18n.t('home')),
          NavigationDestination(icon: const Icon(Icons.receipt_long_outlined), selectedIcon: const Icon(Icons.receipt_long), label: i18n.t('my_requests')),
          NavigationDestination(icon: const Icon(Icons.more_horiz), selectedIcon: const Icon(Icons.more), label: i18n.t('more')),
        ],
      ),
    );
  }
}
