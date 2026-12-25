import 'package:material_ui/material_ui.dart';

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

  void _go(int page) {
    final time = motion(context, 550);
    time == Duration.zero
        ? _pages.jumpToPage(page)
        : _pages.animateToPage(
            page,
            duration: time,
            curve: Curves.easeInOutCubicEmphasized,
          );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final ink = stepInk(brightness);
    final last = _page == _count - 1;
    final small = isSmall(context);
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_page - 1);
      },
      child: Theme(
        // Buttons and selections take the ink colour on these pages.
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(
            primary: ink,
            onPrimary: brightness == Brightness.dark
                ? stepInk(Brightness.light)
                : Colors.white,
          ),
        ),
        child: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: StepBackground(pages: _pages, brightness: brightness),
              ),
              SafeArea(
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
                            child: StepFade(
                              pages: _pages,
                              brightness: brightness,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          8,
                          24,
                          small ? 12 : 20,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Dots(page: _page, count: _count, color: ink),
                            SizedBox(height: small ? 12 : 20),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                sizeVariant: ButtonSizeVariant.medium,
                                minimumSize: Size.fromHeight(small ? 56 : 64),
                                textStyle: theme.textTheme.titleLargeEmphasized!
                                    .copyWith(fontWeight: FontWeight.w700),
                              ),
                              onPressed: last
                                  ? StoreScope.read(context).finishOnboarding
                                  : () => _go(_page + 1),
                              child: Text(last ? 'Start today' : 'Continue'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.page, required this.count, required this.color});
  final int page;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Step ${page + 1} of $count',
    child: Row(
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: motion(context, 300),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsetsDirectional.only(end: 6),
            width: i == page ? 32 : 10,
            height: 10,
            decoration: BoxDecoration(
              color: color.withValues(alpha: i == page ? 1 : 0.25),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
      ],
    ),
  );
}

class _Words extends StatelessWidget {
  const _Words({required this.title, required this.body, this.big = false});
  final String title;
  final String body;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final ink = stepInk(theme.brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: text.displaySmall!.copyWith(
              color: ink,
              fontSize: switch (isSmall(context)) {
                true => big ? 40 : 28,
                false => big ? 50 : 36,
              },
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              height: 1.08,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          body,
          style: text.bodyLarge!.copyWith(color: ink.withValues(alpha: 0.8)),
        ),
      ],
    );
  }
}

/// A big, slowly turning Expressive shape for Sprout to stand in front of.
class _Shape extends StatefulWidget {
  const _Shape(this.shape);
  final ShapeBorder shape;

  @override
  State<_Shape> createState() => _ShapeState();
}

class _ShapeState extends State<_Shape> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _turn.stop() : _turn.repeat();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _turn,
    child: DecoratedBox(
      decoration: ShapeDecoration(
        color: Colors.white.withValues(
          alpha: Theme.of(context).brightness == Brightness.dark ? 0.08 : 0.28,
        ),
        shape: widget.shape,
      ),
    ),
  );
}

class _Welcome extends StatelessWidget {
  const _Welcome(this.pages);
  final PageController pages;

  @override
  Widget build(BuildContext context) => WelcomeLayout(
    pages: pages,
    backdrop: _Shape(MaterialShapeBorder(shape: MaterialShapes.cookie9Sided)),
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
  Widget build(BuildContext context) => Segment(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: FractionallySizedBox(
      widthFactor: SproutOnCard.peekGap * 0.8,
      child: Text(
        '$habits of $maxHabits habits',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelLargeEmphasized!
            .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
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
    final theme = Theme.of(context);
    return StepLayout(
      text: const _Words(
        title: 'Sundays are for\nlooking back',
        body: 'Ten minutes a week to see what worked and what you saved.',
      ),
      builder: (context, height) => SproutOnCard(
        pages: pages,
        index: 2,
        pose: SproutPose.read,
        height: (height * 0.75 - 205).clamp(110, 420),
        edge: 0.93,
        backdrop: _Shape(MaterialShapeBorder(shape: MaterialShapes.sunny)),
        card: DecoratedBox(
          decoration: BoxDecoration(
            color: Marks.of(context).card,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'I save money in',
                  style: theme.textTheme.titleMediumEmphasized,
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
                    Icon(
                      Icons.lock_rounded,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Everything stays on this phone. No account, nothing '
                        'uploaded.',
                        style: theme.textTheme.bodyMedium!.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
