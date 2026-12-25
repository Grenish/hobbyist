import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../shared/sprout.dart';
import '../shared/visuals.dart';
import 'settings.dart';
import 'theme.dart';
import 'widgets.dart';

class Onboarding extends StatefulWidget {
  const Onboarding({super.key});

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final _pages = PageController();
  int _page = 0;
  static const _count = 3;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Sprout.precache(context);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == _count - 1) {
      StoreScope.read(context).finishOnboarding();
      return;
    }
    final time = motion(context, 450);
    time == Duration.zero
        ? _pages.jumpToPage(_page + 1)
        : _pages.animateToPage(
            _page + 1,
            duration: time,
            curve: Curves.easeInOutCubic,
          );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = CupertinoTheme.brightnessOf(context);
    final ink = stepInk(brightness);
    return GlassScaffold(
      background: StepBackground(pages: _pages, brightness: brightness),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  PageView(
                    controller: _pages,
                    onPageChanged: (p) => setState(() => _page = p),
                    children: [
                      _Welcome(_pages),
                      _PickHabits(_pages),
                      _Sundays(_pages),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: StepFade(pages: _pages, brightness: brightness),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                child: Column(
                  children: [
                    Semantics(
                      label: 'Step ${_page + 1} of $_count',
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _count; i++)
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: ink.withValues(
                                  alpha: i == _page ? 0.9 : 0.25,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(height: isSmall(context) ? 12 : 16),
                    MainButton(
                      label: _page == _count - 1 ? 'Start today' : 'Continue',
                      tint: brightness == Brightness.dark
                          ? const Color(0xFF6A4BE8)
                          : ink,
                      onTap: _next,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Words extends StatelessWidget {
  const _Words({required this.title, required this.body, this.big = false});
  final String title;
  final String body;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final ink = stepInk(CupertinoTheme.brightnessOf(context));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              color: ink,
              fontSize: switch (isSmall(context)) {
                true => big ? 40 : 28,
                false => big ? 50 : 34,
              },
              fontWeight: FontWeight.w800,
              letterSpacing: big ? -1 : -0.4,
              height: 1.08,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          body,
          style: Type.body.copyWith(color: ink.withValues(alpha: 0.8)),
        ),
      ],
    );
  }
}

/// A soft pool of light behind Sprout.
class _Glow extends StatelessWidget {
  const _Glow();

  @override
  Widget build(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            CupertinoColors.white.withValues(alpha: dark ? 0.22 : 0.6),
            CupertinoColors.white.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome(this.pages);
  final PageController pages;

  @override
  Widget build(BuildContext context) => WelcomeLayout(
    pages: pages,
    backdrop: const _Glow(),
    text: const _Words(
      big: true,
      title: 'Grow a little\nevery day',
      body:
          'Hobbyist keeps it to a few good habits, and one honest look back '
          'on Sunday.',
    ),
  );
}

class _PickHabits extends StatelessWidget {
  const _PickHabits(this.pages);
  final PageController pages;

  @override
  Widget build(BuildContext context) {
    final habits = StoreScope.of(context).habits.length;
    return StepLayout(
      text: const _Words(
        title: 'Your daily habits',
        body: 'Tap one to change it, now or any time later.',
      ),
      builder: (context, height) => SproutOnCard(
        pages: pages,
        index: 1,
        pose: SproutPose.peek,
        height: (height * 0.36).clamp(120, 300),
        edge: SproutOnCard.peekEdge,
        hops: habits,
        card: HabitList(header: _Count(habits)),
      ),
    );
  }
}

/// Sits between Sprout's paws.
class _Count extends StatelessWidget {
  const _Count(this.habits);
  final int habits;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 15),
    child: FractionallySizedBox(
      widthFactor: SproutOnCard.peekGap * 0.8,
      child: Text(
        '$habits of $maxHabits habits',
        textAlign: TextAlign.center,
        style: Type.subhead
            .quiet(context)
            .copyWith(fontWeight: FontWeight.w600),
      ),
    ),
  );
}

class _Sundays extends StatelessWidget {
  const _Sundays(this.pages);
  final PageController pages;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final ink = stepInk(CupertinoTheme.brightnessOf(context));
    return StepLayout(
      text: const _Words(
        title: 'Sundays are for\nlooking back',
        body: 'Ten minutes a week to see what worked and what you saved.',
      ),
      builder: (context, height) => SproutOnCard(
        pages: pages,
        index: 2,
        pose: SproutPose.read,
        height: (height * 0.75 - 190).clamp(110, 440),
        // Sprout sits behind the glass, toes showing through.
        edge: 0.9,
        inFront: false,
        backdrop: const _Glow(),
        card: GlassContainer(
          useOwnLayer: true,
          shape: const LiquidRoundedSuperellipse(borderRadius: 30),
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'I save money in',
                style: Type.headline.copyWith(color: ink),
              ),
              const SizedBox(height: 12),
              ChoiceRow(
                values: currencies,
                selected: store.data.currency,
                label: (c) => c,
                onSelect: store.setCurrency,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(CupertinoIcons.lock_fill, size: 18, color: ink),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Everything stays on this device. No account, nothing '
                      'uploaded.',
                      style: Type.subhead.copyWith(color: ink),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
