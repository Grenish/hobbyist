import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/stats.dart';

/// Colours and type a platform hands to the drawings in this file.
class VisualStyle {
  const VisualStyle({
    required this.done,
    required this.onDone,
    required this.track,
    required this.today,
    required this.ink,
    required this.quiet,
    required this.label,
  });

  final Color done;
  final Color onDone;
  final Color track;
  final Color today;
  final Color ink;
  final Color quiet;
  final TextStyle label;
}

/// Zero when the system asks for less motion.
Duration motion(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

/// A progress ring that starts at twelve o'clock.
class Ring extends StatelessWidget {
  const Ring({
    super.key,
    required this.value,
    required this.color,
    required this.track,
    required this.stroke,
    this.child,
  });

  final double value;
  final Color color;
  final Color track;
  final double stroke;
  final Widget? child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value),
    duration: motion(context, 600),
    curve: Curves.easeOutCubic,
    builder: (context, v, child) => CustomPaint(
      painter: _RingPainter(v, color, track, stroke),
      child: child,
    ),
    child: child,
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.track, this.stroke);
  final double value;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, paint..color = track);
    if (value > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * value.clamp(0, 1),
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

String _daySummary(AppData data, DateTime day) {
  final s = data.scoreOn(day);
  return '${longDate(day)}, '
      '${s.logged ? '${s.done} of ${s.total} done' : 'not logged'}';
}

/// Seven days, Monday to Sunday. Swipe for earlier weeks.
class WeekStrip extends StatefulWidget {
  const WeekStrip({
    super.key,
    required this.data,
    required this.today,
    required this.selected,
    required this.onSelect,
    required this.style,
    required this.selectedDecoration,
  });

  final AppData data;
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final VisualStyle style;
  final Decoration selectedDecoration;

  @override
  State<WeekStrip> createState() => _WeekStripState();
}

class _WeekStripState extends State<WeekStrip> {
  // Page 0 is the current week; higher pages go back in time.
  late final _pages = PageController(initialPage: _pageOf(widget.selected));

  int _pageOf(DateTime day) =>
      widget.today.monday.difference(day.monday).inDays ~/ 7;

  @override
  void didUpdateWidget(WeekStrip old) {
    super.didUpdateWidget(old);
    if (old.selected == widget.selected && old.today == widget.today) return;
    final page = _pageOf(widget.selected);
    if (_pages.hasClients && _pages.page?.round() != page) {
      final time = motion(context, 350);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_pages.hasClients) return;
        time == Duration.zero
            ? _pages.jumpToPage(page)
            : _pages.animateToPage(
                page,
                duration: time,
                curve: Curves.easeOutCubic,
              );
      });
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final style = widget.style;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: SizedBox(
        height: 62 + scaler.scale(16),
        child: PageView.builder(
          controller: _pages,
          reverse: true,
          itemBuilder: (context, page) {
            final monday = widget.today.monday.plusDays(-7 * page);
            return Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(child: _day(monday.plusDays(i), style)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _day(DateTime day, VisualStyle style) {
    final isToday = day == widget.today;
    final future = day.isAfter(widget.today);
    final score = widget.data.scoreOn(day);
    final selected = day == widget.selected;
    final ink = future ? style.quiet.withValues(alpha: 0.45) : style.ink;

    return Semantics(
      button: !future,
      enabled: !future,
      selected: selected,
      label: _daySummary(widget.data, day),
      onTap: future ? null : () => widget.onSelect(day),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: future ? null : () => widget.onSelect(day),
        child: AnimatedContainer(
          duration: motion(context, 200),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: selected
              ? widget.selectedDecoration
              : const BoxDecoration(),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                weekdayShort(day),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: style.label.copyWith(
                  color: isToday
                      ? style.ink
                      : future
                      ? ink
                      : style.quiet,
                  fontWeight: isToday ? FontWeight.w700 : null,
                ),
              ),
              SizedBox.square(
                dimension: 36,
                child: Ring(
                  value: score.logged ? score.ratio : 0,
                  color: style.done,
                  track: isToday
                      ? style.today
                      : future
                      ? style.track.withValues(alpha: 0.4)
                      : style.track,
                  stroke: 3.5,
                  child: Center(
                    child: AnimatedContainer(
                      duration: motion(context, 300),
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: score.perfect
                            ? style.done
                            : style.done.withValues(alpha: 0),
                      ),
                      child: Text(
                        '${day.day}',
                        style: style.label.copyWith(
                          fontWeight: FontWeight.w600,
                          color: score.perfect ? style.onDone : ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One month as a grid. The deeper the green, the more was done.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.data,
    required this.month,
    required this.today,
    required this.selected,
    required this.onSelect,
    required this.style,
  });

  final AppData data;

  /// Any day in the month.
  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final VisualStyle style;

  @override
  Widget build(BuildContext context) {
    final first = DateTime.utc(month.year, month.month);
    final start = first.monday;
    // Always six rows, so the sheet keeps its height from month to month.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (final d in weekdays)
                  Expanded(
                    child: Center(
                      child: Text(
                        d.substring(0, 1),
                        style: style.label.copyWith(color: style.quiet),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          for (var week = 0; week < 6; week++)
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(child: _cell(context, start.plusDays(week * 7 + i))),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, DateTime day) {
    if (day.month != month.month) return const SizedBox(height: 46);
    final future = day.isAfter(today);
    final score = data.scoreOn(day);
    final Color fill = score.logged
        ? Color.lerp(style.track, style.done, 0.12 + 0.88 * score.ratio)!
        : style.track.withValues(alpha: 0);
    final ink = future
        ? style.quiet.withValues(alpha: 0.45)
        : score.logged && score.ratio > 0.6
        ? style.onDone
        : style.ink;
    return Semantics(
      button: !future,
      enabled: !future,
      selected: day == selected,
      label: _daySummary(data, day),
      onTap: future ? null : () => onSelect(day),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: future ? null : () => onSelect(day),
        child: SizedBox(
          height: 46,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fill,
                border: day == selected
                    ? Border.all(color: style.ink, width: 2)
                    : day == today
                    ? Border.all(color: style.today, width: 2.5)
                    : null,
              ),
              child: Text(
                '${day.day}',
                style: style.label.copyWith(
                  color: ink,
                  fontWeight: day == today ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Average completion per month. Tap a month to read it.
class MonthBars extends StatefulWidget {
  const MonthBars({
    super.key,
    required this.stats,
    required this.today,
    required this.style,
    required this.readout,
  });

  final YearStats stats;
  final DateTime today;
  final VisualStyle style;
  final TextStyle readout;

  @override
  State<MonthBars> createState() => _MonthBarsState();
}

class _MonthBarsState extends State<MonthBars> {
  int? _picked;

  @override
  void didUpdateWidget(MonthBars old) {
    super.didUpdateWidget(old);
    if (old.stats.year != widget.stats.year) _picked = null;
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final all = widget.stats.months;
    final month =
        _picked ??
        (widget.stats.year == widget.today.year
            ? widget.today.month
            : all.lastWhere((m) => m.logged > 0, orElse: () => all.last).month);
    final m = all[month - 1];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          m.logged == 0
              ? '${months[month - 1]}: nothing logged'
              : '${months[month - 1]}: ${percent(m.average)} '
                    'over ${plural(m.logged, 'day')}',
          style: widget.readout,
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 120,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final s in all)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: s.month == month,
                    label: s.logged == 0
                        ? '${months[s.month - 1]}, nothing logged'
                        : '${months[s.month - 1]}, ${percent(s.average)}, '
                              '${plural(s.logged, 'day')} logged',
                    onTap: () => setState(() => _picked = s.month),
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _picked = s.month),
                      child: _bar(context, s, s.month == month, style),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(height: 1, color: style.track),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Row(
              children: [
                for (final s in all)
                  Expanded(
                    child: Center(
                      child: Text(
                        months[s.month - 1].substring(0, 1),
                        style: style.label.copyWith(
                          color: s.month == month ? style.ink : style.quiet,
                          fontWeight: s.month == month ? FontWeight.w700 : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _bar(BuildContext context, MonthStat s, bool on, VisualStyle style) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: on
              ? style.track.withValues(alpha: 0.5)
              : style.track.withValues(alpha: 0),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        ),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: s.average),
            duration: motion(context, 500),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => FractionallySizedBox(
              heightFactor: v,
              widthFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: style.done,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A thin bar for a habit's success rate.
class RateBar extends StatelessWidget {
  const RateBar({super.key, required this.value, required this.style});
  final double value;
  final VisualStyle style;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: SizedBox(
      height: 8,
      child: ColoredBox(
        color: style.track,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value),
          duration: motion(context, 500),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: v,
            child: ColoredBox(color: style.done),
          ),
        ),
      ),
    ),
  );
}

/// Owns a text controller for a field that saves as you type. Give it a key
/// that changes with the record being edited.
class TextHolder extends StatefulWidget {
  const TextHolder({super.key, required this.initial, required this.builder});
  final String initial;
  final Widget Function(BuildContext, TextEditingController) builder;

  @override
  State<TextHolder> createState() => _TextHolderState();
}

class _TextHolderState extends State<TextHolder> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}

/// Keeps the store in step with the app's lifecycle.
class StoreLifecycle extends StatefulWidget {
  const StoreLifecycle({
    super.key,
    required this.onResume,
    required this.onLeave,
    required this.child,
  });
  final VoidCallback onResume;
  final VoidCallback onLeave;
  final Widget child;

  @override
  State<StoreLifecycle> createState() => _StoreLifecycleState();
}

class _StoreLifecycleState extends State<StoreLifecycle> {
  late final _listener = AppLifecycleListener(
    onResume: () => widget.onResume(),
    onInactive: () => widget.onLeave(),
    onPause: () => widget.onLeave(),
  );

  @override
  void initState() {
    super.initState();
    _listener; // Starts listening.
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
