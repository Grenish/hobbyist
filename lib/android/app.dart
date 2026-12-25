import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import 'onboarding.dart';
import 'progress.dart';
import 'reviews.dart';
import 'rules.dart';
import 'theme.dart';
import 'today.dart';

class AndroidApp extends StatelessWidget {
  const AndroidApp({super.key});

  static final _light = androidTheme(Brightness.light);
  static final _dark = androidTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) {
    final data = StoreScope.of(context).data;
    return MaterialApp(
      title: 'Hobbyist',
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: themeModeOf(data.look),
      home: data.onboarded ? const _Home() : const Onboarding(),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => PopScope(
    // Back returns to Today before it leaves the app.
    canPop: _tab == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => _tab = 0);
    },
    child: Scaffold(
      body: IndexedStack(
        index: _tab,
        children: const [TodayTab(), ProgressTab(), ReviewsTab(), RulesTab()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline_rounded),
            selectedIcon: Icon(Icons.check_circle_rounded),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_rounded),
            label: 'Progress',
          ),
          NavigationDestination(
            icon: Icon(Icons.rate_review_outlined),
            selectedIcon: Icon(Icons.rate_review_rounded),
            label: 'Reviews',
          ),
          NavigationDestination(
            icon: Icon(Icons.flag_outlined),
            selectedIcon: Icon(Icons.flag_rounded),
            label: 'Rules',
          ),
        ],
      ),
    ),
  );
}
