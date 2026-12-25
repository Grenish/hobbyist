import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/stats.dart';
import '../data/store.dart';
import '../shared/habit_icons.dart';
import '../shared/visuals.dart';
import 'reviews.dart';
import 'theme.dart';
import 'widgets.dart';

String todayTitle(Store store) => store.selected == store.today
    ? 'Today'
    : weekdays[store.selected.weekday - 1];

class TodayTab extends StatelessWidget {
  const TodayTab({super.key, required this.controller});
  final GlassLargeTitleController controller;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final day = store.selected;
    final isToday = day == store.today;
    final score = store.data.scoreOn(day);
    final streak = streakLine(store.data, day, store.today);
    final habits = store.data.habitsOn(day);

    return TabContent(
      controller: controller,
      title: todayTitle(store),
      subtitle: isToday
          ? longDate(day)
          : '${day.day} ${months[day.month - 1]} ${day.year}',
      children: [
        if (store.saveFailed) ...[
          Panel(
            child: Text(
              'Your last change could not be saved. Free up some storage on '
              'this device, then change something to try again.',
              style: Type.subhead.copyWith(
                color: CupertinoColors.systemRed.resolveFrom(context),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Panel(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
          child: Column(
            children: [
              WeekStrip(
                data: store.data,
                today: store.today,
                selected: day,
                onSelect: store.select,
                style: visualsOf(context),
                selectedDecoration: BoxDecoration(
                  color: color(context, CupertinoColors.tertiarySystemFill),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    ScoreRing(score: score),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            scoreLine(score, isToday: isToday),
                            style: Type.title2.ink(context),
                          ),
                          if (streak != null) ...[
                            const SizedBox(height: 2),
                            Text(streak, style: Type.subhead.quiet(context)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Rows(
          indent: 54,
          children: [
            for (final h in habits)
              _HabitRow(key: ValueKey(h.id), habit: h, day: day),
          ],
        ),
        const SizedBox(height: 16),
        TextHolder(
          key: ValueKey('note-${day.key}'),
          initial: store.data.logOn(day).note,
          builder: (context, controller) => PanelField(
            controller: controller,
            hint: 'Add a note',
            maxLines: 5,
            onChanged: (t) => store.setNote(day, t),
          ),
        ),
        if (isToday &&
            day.weekday == DateTime.sunday &&
            !store.data.reviewFor(day).done) ...[
          const SizedBox(height: 16),
          Rows(
            children: [
              RowItem(
                title: 'It’s Sunday',
                subtitle: 'Ten minutes to review your week.',
                onTap: () => push(context, ReviewPage(sunday: day)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The day's score as an activity-style ring, gold on a perfect day.
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, this.size = 92});
  final DayScore score;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${score.done} of ${score.total} habits done',
    excludeSemantics: true,
    child: SizedBox.square(
      dimension: size,
      child: Ring(
        value: score.ratio,
        color: color(context, score.perfect ? todayColor : doneColor),
        track: color(context, CupertinoColors.systemGrey5),
        stroke: size * 0.12,
        child: Center(
          child: MediaQuery.withNoTextScaling(
            child: Text(
              '${score.done}/${score.total}',
              style: Type.title2.ink(context).copyWith(fontSize: size * 0.26),
            ),
          ),
        ),
      ),
    ),
  );
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({super.key, required this.habit, required this.day});
  final Habit habit;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final mark = store.data.logOn(day).marks[habit.id];
    final done = mark == true;
    final warn =
        !done && day == store.today && store.data.missedBefore(habit, day);

    void set(bool? value) {
      HapticFeedback.lightImpact();
      store.mark(day, habit.id, value);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () => set(done ? null : true),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
          child: Row(
            children: [
              Icon(
                iconOf(habit.icon),
                size: 24,
                color: color(context, done ? doneColor : accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(habit.name, style: Type.body.ink(context)),
                    if (warn)
                      Text(
                        'Missed yesterday. Don’t miss twice.',
                        style: Type.footnote.quiet(context),
                      ),
                  ],
                ),
              ),
              _MarkButton(
                label: '${habit.name}: missed',
                icon: CupertinoIcons.xmark,
                on: mark == false,
                fill: CupertinoColors.systemRed,
                ink: CupertinoColors.white,
                onTap: () => set(mark == false ? null : false),
              ),
              _MarkButton(
                label: '${habit.name}: done',
                icon: CupertinoIcons.checkmark_alt,
                on: done,
                fill: doneColor,
                ink: onDoneColor,
                onTap: () => set(done ? null : true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MarkButton extends StatelessWidget {
  const _MarkButton({
    required this.label,
    required this.icon,
    required this.on,
    required this.fill,
    required this.ink,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool on;
  final Color fill;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    toggled: on,
    button: true,
    onTap: onTap,
    excludeSemantics: true,
    child: CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(48, 48),
      onPressed: onTap,
      child: AnimatedContainer(
        duration: motion(context, 200),
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color(context, on ? fill : CupertinoColors.tertiarySystemFill),
        ),
        child: Icon(
          icon,
          size: icon == CupertinoIcons.xmark ? 16 : 21,
          color: on
              ? color(context, ink)
              : CupertinoColors.label
                    .resolveFrom(context)
                    .withValues(alpha: 0.6),
        ),
      ),
    ),
  );
}

Future<void> pickDay(BuildContext context) {
  final store = StoreScope.read(context);
  return GlassModalSheet.show<void>(
    context: context,
    detents: const {GlassSheetDetent.fitted},
    // A veil under the dates, so colours behind the glass don't compete with
    // the greens that mean something.
    builder: (context) => ColoredBox(
      color: color(context, cardColor).withValues(alpha: 0.72),
      child: _DayPicker(store: store),
    ),
  );
}

class _DayPicker extends StatefulWidget {
  const _DayPicker({required this.store});
  final Store store;

  @override
  State<_DayPicker> createState() => _DayPickerState();
}

class _DayPickerState extends State<_DayPicker> {
  late DateTime _month = DateTime.utc(
    widget.store.selected.year,
    widget.store.selected.month,
  );

  void _move(int by) =>
      setState(() => _month = DateTime.utc(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final last = DateTime.utc(store.today.year, store.today.month);
    Widget arrow(String label, IconData icon, VoidCallback? onTap) => Semantics(
      label: label,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: onTap,
        child: Icon(icon, size: 22),
      ),
    );
    // The sheet hands over its own scrolling, so a drag can also dismiss it.
    final scroll = ScrollControllerProvider.of(context);
    return SingleChildScrollView(
      controller: scroll?.controller,
      physics: scroll?.physics,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${months[_month.month - 1]} ${_month.year}',
                  style: Type.title2.ink(context),
                ),
              ),
              arrow(
                'Previous month',
                CupertinoIcons.chevron_back,
                () => _move(-1),
              ),
              arrow(
                'Next month',
                CupertinoIcons.chevron_forward,
                _month.isBefore(last) ? () => _move(1) : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          MonthGrid(
            data: store.data,
            month: _month,
            today: store.today,
            selected: store.selected,
            style: visualsOf(context),
            onSelect: (d) {
              store.select(d);
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }
}
