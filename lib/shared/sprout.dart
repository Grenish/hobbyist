import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Sprout's three animations. They are rendered by `tool/sprout`.
enum SproutPose {
  wave(760 / 800, 'Sprout, a small yellow plant, waves hello'),
  peek(640 / 480, 'Sprout peeks over the list'),
  read(760 / 760, 'Sprout reads a book next to a stack of coins');

  const SproutPose(this.aspect, this.label);
  static const _folder = 'assets/sprout';

  /// Width over height.
  final double aspect;
  final String label;

  AssetImage image({required bool moving}) =>
      AssetImage('$_folder/$name${moving ? '' : '-still'}.webp');

  /// The shadow on the floor. There is no floor to see while peeking.
  AssetImage? get shadow =>
      this == peek ? null : AssetImage('$_folder/$name-shadow.webp');
}

/// The onboarding character. Hops when tapped and whenever [hops] changes.
class Sprout extends StatefulWidget {
  const Sprout(this.pose, {super.key, this.hops = 0});
  final SproutPose pose;
  final int hops;

  /// Loads every pose ahead of time, so none pops in late.
  static void precache(BuildContext context) {
    final moving = !MediaQuery.disableAnimationsOf(context);
    for (final pose in SproutPose.values) {
      precacheImage(pose.image(moving: moving), context);
      if (pose.shadow case final shadow?) precacheImage(shadow, context);
    }
  }

  @override
  State<Sprout> createState() => _SproutState();
}

class _SproutState extends State<Sprout> with SingleTickerProviderStateMixin {
  late final _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  @override
  void didUpdateWidget(Sprout old) {
    super.didUpdateWidget(old);
    if (old.hops != widget.hops) _jump();
  }

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  void _jump() {
    if (!MediaQuery.disableAnimationsOf(context)) _hop.forward(from: 0);
  }

  /// Crouch, leap, then settle: how high, and how much taller than normal.
  static (double, double) _pose(double t) {
    if (t < 0.2) return (0, -0.09 * math.sin(math.pi / 2 * t / 0.2));
    if (t < 0.6) {
      final air = (t - 0.2) / 0.4;
      return (
        0.09 * math.sin(math.pi * air),
        -0.09 + 0.14 * math.sin(math.pi * air) + 0.03 * air,
      );
    }
    final rest = (t - 0.6) / 0.4;
    return (0, -0.06 * math.cos(math.pi * 1.5 * rest) * (1 - rest));
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: widget.pose.label,
    child: GestureDetector(
      excludeFromSemantics: true,
      onTap: () {
        HapticFeedback.lightImpact();
        _jump();
      },
      child: AspectRatio(
        aspectRatio: widget.pose.aspect,
        child: LayoutBuilder(
          builder: (context, box) => AnimatedBuilder(
            animation: _hop,
            builder: (context, sprout) {
              final (up, stretch) = _hop.isAnimating
                  ? _pose(_hop.value)
                  : (0.0, 0.0);
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.pose.shadow case final shadow?)
                    // Fainter the further Sprout is from the floor.
                    _picture(shadow, AlwaysStoppedAnimation(1 - up * 5)),
                  Transform.translate(
                    offset: Offset(0, -up * box.maxHeight),
                    child: Transform.scale(
                      alignment: Alignment.bottomCenter,
                      scaleX: 1 - stretch * 0.7,
                      scaleY: 1 + stretch,
                      child: sprout,
                    ),
                  ),
                ],
              );
            },
            child: _picture(
              widget.pose.image(
                moving: !MediaQuery.disableAnimationsOf(context),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _picture(AssetImage image, [Animation<double>? opacity]) => Image(
    image: image,
    opacity: opacity,
    fit: BoxFit.contain,
    gaplessPlayback: true,
    excludeFromSemantics: true,
    filterQuality: FilterQuality.medium,
  );
}

/// Dark indigo on the light pages, white on the dark ones.
Color stepInk(Brightness b) =>
    b == Brightness.dark ? const Color(0xFFFFFFFF) : const Color(0xFF22124F);

/// The top and bottom colour of each step.
const _light = [
  (Color(0xFFB49BFF), Color(0xFFE4D6FF)),
  (Color(0xFF8CBDFF), Color(0xFFDDEBFF)),
  (Color(0xFFFF9F95), Color(0xFFFFE3DC)),
];
const _dark = [
  (Color(0xFF3B2880), Color(0xFF160E30)),
  (Color(0xFF1B4279), Color(0xFF0A1730)),
  (Color(0xFF70303E), Color(0xFF260F16)),
];

/// The colour [page] fades to at the bottom, halfway pages included.
(Color, Color) stepColors(double page, Brightness brightness) {
  final steps = brightness == Brightness.dark ? _dark : _light;
  final p = page.clamp(0, steps.length - 1).toDouble();
  final a = steps[p.floor()], b = steps[p.ceil()];
  final t = p - p.floor();
  return (Color.lerp(a.$1, b.$1, t)!, Color.lerp(a.$2, b.$2, t)!);
}

/// Rebuilds with the page being shown, halfway pages included.
class PageBuilder extends StatelessWidget {
  const PageBuilder({
    super.key,
    required this.pages,
    required this.builder,
    this.child,
  });
  final PageController pages;
  final Widget Function(BuildContext context, double page, Widget? child)
  builder;
  final Widget? child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: pages,
    builder: (context, child) => builder(
      context,
      pages.hasClients && pages.position.haveDimensions
          ? pages.page!
          : pages.initialPage.toDouble(),
      child,
    ),
    child: child,
  );
}

/// The full-screen colour, blending from step to step along with the swipe.
class StepBackground extends StatelessWidget {
  const StepBackground({
    super.key,
    required this.pages,
    required this.brightness,
  });
  final PageController pages;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) => PageBuilder(
    pages: pages,
    builder: (context, page, _) {
      final (top, bottom) = stepColors(page, brightness);
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            // Flat from here down, so [StepFade] matches it.
            end: const Alignment(0, 0.55),
            colors: [top, bottom],
          ),
        ),
        child: const SizedBox.expand(),
      );
    },
  );
}

/// Fades whatever scrolls behind the buttons into the background.
class StepFade extends StatelessWidget {
  const StepFade({super.key, required this.pages, required this.brightness});
  final PageController pages;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: PageBuilder(
      pages: pages,
      builder: (context, page, _) {
        final bottom = stepColors(page, brightness).$2;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [bottom.withValues(alpha: 0), bottom],
            ),
          ),
          child: const SizedBox(height: _fade, width: double.infinity),
        );
      },
    ),
  );
}

/// Lets its child trail behind the page it is on.
class Parallax extends StatelessWidget {
  const Parallax({
    super.key,
    required this.pages,
    required this.index,
    required this.child,
  });
  final PageController pages;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final width = MediaQuery.sizeOf(context).width;
    return PageBuilder(
      pages: pages,
      builder: (context, page, child) => Transform.translate(
        offset: Offset((index - page) * width * 0.3, 0),
        child: child,
      ),
      child: child,
    );
  }
}

/// Small phones get smaller headlines and less space around things.
bool isSmall(BuildContext context) => MediaQuery.sizeOf(context).height < 700;

const _maxText = 560.0;
const _fade = 28.0;

/// The first step: a big Sprout with the words below, or beside it when the
/// screen is wider than it is tall.
class WelcomeLayout extends StatelessWidget {
  const WelcomeLayout({
    super.key,
    required this.pages,
    required this.backdrop,
    required this.text,
  });
  final PageController pages;

  /// Drawn as a square behind Sprout.
  final Widget backdrop;
  final Widget text;

  Widget _hero(double height) => Parallax(
    pages: pages,
    index: 0,
    child: SizedBox(
      width: height * SproutPose.wave.aspect,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.square(dimension: height * 0.86, child: backdrop),
          const Sprout(SproutPose.wave),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final (w, h) = (box.maxWidth, box.maxHeight);
      if (w > h * 1.2) {
        final hero = math.min(math.min(h, w / 2), 520.0);
        return Row(
          children: [
            Expanded(child: Center(child: _hero(hero))),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: text,
                ),
              ),
            ),
          ],
        );
      }
      // A little wider than the screen: the props may run off the edge.
      final hero = math.min(
        w * 1.06 / SproutPose.wave.aspect,
        // Leaves room for the words.
        (h - MediaQuery.textScalerOf(context).scale(200)).clamp(180.0, 720.0),
      );
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: h, minWidth: w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Shares the spare room between above and below Sprout.
              const SizedBox(),
              SizedBox(
                height: hero,
                child: OverflowBox(
                  maxWidth: double.infinity,
                  child: _hero(hero),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, _fade),
                child: SizedBox(width: math.min(w, _maxText), child: text),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// The later steps: words on top, then whatever Sprout is busy with.
class StepLayout extends StatelessWidget {
  const StepLayout({super.key, required this.text, required this.builder});
  final Widget text;

  /// Gets the height of the page.
  final Widget Function(BuildContext context, double height) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: math.max(16, (box.maxWidth - _maxText) / 2),
      ).copyWith(top: isSmall(context) ? 16 : _fade, bottom: _fade),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: text,
          ),
          const SizedBox(height: 12),
          builder(context, box.maxHeight),
        ],
      ),
    ),
  );
}

/// Sprout above a card and touching it.
class SproutOnCard extends StatelessWidget {
  const SproutOnCard({
    super.key,
    required this.pages,
    required this.index,
    required this.pose,
    required this.height,
    required this.edge,
    required this.card,
    this.backdrop,
    this.inFront = true,
    this.hops = 0,
  });

  final PageController pages;
  final int index;
  final SproutPose pose;
  final double height;

  /// How far down the picture the card's top edge goes, from 0 to 1.
  final double edge;
  final Widget card;
  final Widget? backdrop;

  /// Whether Sprout covers the card or the card covers Sprout.
  final bool inFront;
  final int hops;

  /// Where the peeking Sprout's paws hold on.
  static const peekEdge = 0.806;

  /// The room between the paws, as a share of the picture's width.
  static const peekGap = 0.42;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = math.min(height * pose.aspect, box.maxWidth);
      final h = w / pose.aspect;
      final sprout = Positioned(
        top: 0,
        left: (box.maxWidth - w) / 2,
        width: w,
        height: h,
        child: Parallax(
          pages: pages,
          index: index,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (backdrop != null)
                SizedBox.square(dimension: h * 0.94, child: backdrop),
              Sprout(pose, hops: hops),
            ],
          ),
        ),
      );
      final below = Padding(
        padding: EdgeInsets.only(top: h * edge),
        child: card,
      );
      return Stack(
        clipBehavior: Clip.none,
        children: inFront ? [below, sprout] : [sprout, below],
      );
    },
  );
}
