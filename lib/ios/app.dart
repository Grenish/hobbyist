import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../data/stats.dart';
import '../data/store.dart';
import 'onboarding.dart';
import 'progress.dart';
import 'reviews.dart';
import 'rules.dart';
import 'settings.dart';
import 'theme.dart';
import 'today.dart';
import 'widgets.dart';

class IosApp extends StatelessWidget {
  const IosApp({super.key});

  @override
  Widget build(BuildContext context) {
    final data = StoreScope.of(context).data;
    return LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(),
      // Slower iPhones step down to simpler glass, but never below the level
      // that still blurs what scrolls under the bars. Debug builds are too slow
      // to judge by, so they always show the full effect.
      adaptiveQuality: !kDebugMode,
      adaptiveConfig: const GlassAdaptiveScopeConfig(
        minQuality: GlassQuality.standard,
        frostStep: true,
      ),
      child: CupertinoApp(
        title: 'Hobbyist',
        debugShowCheckedModeBanner: false,
        theme: iosTheme(data.look),
        // The glass widgets still read their theme from the Cupertino library
        // bundled with Flutter; this hands ours over.
        // ignore: deprecated_member_use
        builder: (context, child) => CupertinoUiCompatibilityBridge(
          child: DefaultTextStyle(style: Type.body.ink(context), child: child!),
        ),
        home: data.onboarded ? const _Home() : const Onboarding(),
      ),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  late final _opening = StoreScope.read(context).opening;

  @override
  void initState() {
    super.initState();
    _opening.addListener(_open);
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  /// Goes where a tapped notification or widget points.
  void _open() {
    final to = _opening.value;
    if (to == null || !mounted) return;
    _opening.value = null;
    final store = StoreScope.read(context);
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => _tab = 0);
    store.select(store.today);
    if (to.review != null) push(context, ReviewPage(sunday: to.review!));
  }

  final _titles = List.generate(4, (_) => GlassLargeTitleController());
  int _tab = 0;
  int? _year;

  @override
  void dispose() {
    _opening.removeListener(_open);
    for (final t in _titles) {
      t.dispose();
    }
    super.dispose();
  }

  void _select(int tab) {
    if (tab != _tab) return setState(() => _tab = tab);
    // Tapping the current tab scrolls to the top, as in Apple's apps.
    final scroll = _titles[tab].scrollController;
    if (!scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) return scroll.jumpTo(0);
    scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final year = _year ?? store.today.year;
    final first = store.data.firstYear;

    GlassIconButton action(String label, IconData icon, VoidCallback? onTap) =>
        GlassIconButton(
          icon: Icon(icon),
          semanticLabel: label,
          onPressed: onTap,
        );

    return GlassScaffold(
      background: const PageBackground(),
      appBar: GlassAppBar(
        padding: barPadding,
        title: Text([todayTitle(store), 'Progress', 'Reviews', 'Rules'][_tab]),
        largeTitleController: _titles[_tab],
        leading: _tab == 0 && store.selected != store.today
            ? GlassButton.custom(
                width: 76,
                height: 44,
                shape: const LiquidRoundedSuperellipse(borderRadius: 22),
                label: 'Back to today',
                onTap: () => store.select(store.today),
                child: Text('Today', style: Type.body.ink(context)),
              )
            : null,
        actions: switch (_tab) {
          0 => [
            action(
              'Pick a day',
              CupertinoIcons.calendar,
              () => pickDay(context),
            ),
            action(
              'Settings',
              CupertinoIcons.gear_alt,
              () => push(context, const SettingsPage()),
            ),
          ],
          1 when first < store.today.year => [
            action(
              'Previous year',
              CupertinoIcons.chevron_back,
              year > first ? () => setState(() => _year = year - 1) : null,
            ),
            action(
              'Next year',
              CupertinoIcons.chevron_forward,
              year < store.today.year
                  ? () => setState(() => _year = year + 1)
                  : null,
            ),
          ],
          _ => null,
        },
      ),
      bottomBar: GlassTabBar.bottom(
        selectedIndex: _tab,
        onTabSelected: _select,
        tabs: const [
          GlassTab(
            label: 'Today',
            icon: Icon(CupertinoIcons.checkmark_circle),
            activeIcon: Icon(CupertinoIcons.checkmark_circle_fill),
          ),
          GlassTab(
            label: 'Progress',
            icon: Icon(CupertinoIcons.chart_bar),
            activeIcon: Icon(CupertinoIcons.chart_bar_fill),
          ),
          GlassTab(
            label: 'Reviews',
            icon: Icon(CupertinoIcons.square_pencil),
            activeIcon: Icon(CupertinoIcons.square_pencil_fill),
          ),
          GlassTab(
            label: 'Rules',
            icon: Icon(CupertinoIcons.flag),
            activeIcon: Icon(CupertinoIcons.flag_fill),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          TodayTab(controller: _titles[0]),
          ProgressTab(controller: _titles[1], year: year),
          ReviewsTab(controller: _titles[2]),
          RulesTab(controller: _titles[3]),
        ],
      ),
    );
  }
}
