import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/stats.dart';
import '../data/store.dart';
import '../shared/visuals.dart';
import 'reviews.dart';
import 'score_shape.dart';
import 'settings.dart';
import '../shared/habit_icons.dart';
import 'theme.dart';
import 'widgets.dart';

class TodayTab extends StatelessWidget {
  const TodayTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final day = store.selected;
    final isToday = day == store.today;
    final score = store.data.scoreOn(day);
    final streak = streakLine(store.data, day, store.today);

    return TabPage(
      title: isToday ? 'Today' : weekdays[day.weekday - 1],
      subtitle: isToday
          ? longDate(day)
          : '${day.day} ${months[day.month - 1]} ${day.year}',
      actions: [
        if (!isToday)
          TextButton(
            onPressed: () => store.select(store.today),
            child: const Text('Today'),
          ),
        IconButton(
          tooltip: 'Pick a day',
          onPressed: () => _pickDay(context),
          icon: const Icon(Icons.calendar_month_rounded),
        ),
        IconButton(
          tooltip: 'Settings',
          onPressed: () => push(context, const SettingsPage()),
          icon: const Icon(Icons.settings_rounded),
        ),
      ],
      children: [
        if (store.saveFailed) ...[
          Segment(
            color: theme.colorScheme.errorContainer,
            child: Text(
              'Your last change could not be saved. Free up some storage on '
              'this phone, then change something to try again.',
              style: theme.textTheme.bodyMedium!.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        WeekStrip(
          data: store.data,
          today: store.today,
          selected: day,
          onSelect: store.select,
          style: visualsOf(context),
          selectedDecoration: BoxDecoration(
            color: Marks.of(context).card,
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            ScoreShape(score: score),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    scoreLine(score, isToday: isToday),
                    style: theme.textTheme.headlineSmallEmphasized,
                  ),
                  if (streak != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      streak,
                      style: theme.textTheme.bodyLarge!.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Segments(
          children: [
            for (final h in store.data.habitsOn(day))
              _HabitRow(key: ValueKey(h.id), habit: h, day: day),
          ],
        ),
        const SizedBox(height: 16),
        TextHolder(
          key: ValueKey('note-${day.key}'),
          initial: store.data.logOn(day).note,
          builder: (context, controller) => TextField(
            controller: controller,
            minLines: 1,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Add a note'),
            onChanged: (t) => store.setNote(day, t),
          ),
        ),
        if (isToday &&
            day.weekday == DateTime.sunday &&
            !store.data.reviewFor(day).done) ...[
          const SizedBox(height: 16),
          SegmentTile(
            color: theme.colorScheme.tertiaryContainer,
            title: 'It’s Sunday',
            subtitle: 'Ten minutes to review your week.',
            trailing: const Icon(Icons.arrow_forward_rounded),
            onTap: () => push(context, ReviewPage(sunday: day)),
          ),
        ],
      ],
    );
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({super.key, required this.habit, required this.day});
  final Habit habit;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final marks = Marks.of(context);
    final mark = store.data.logOn(day).marks[habit.id];
    final done = mark == true;
    final warn =
        !done && day == store.today && store.data.missedBefore(habit, day);
    final ink = done ? marks.onDoneSoft : theme.colorScheme.onSurface;

    void set(bool? value) => store.mark(day, habit.id, value);

    return TweenAnimationBuilder<BorderRadius?>(
      // A finished habit rounds off into a pill.
      tween: BorderRadiusTween(
        end: done ? BorderRadius.circular(34) : SegmentEnds.radiusOf(context),
      ),
      duration: motion(context, 350),
      curve: Curves.easeOutCubic,
      builder: (context, radius, child) => Material(
        color: done ? marks.doneSoft : Marks.of(context).card,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
      child: InkWell(
        onTap: () => set(done ? null : true),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 12, 6),
            child: Row(
              children: [
                Icon(iconOf(habit.icon), color: ink),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        habit.name,
                        style: theme.textTheme.titleMediumEmphasized!.copyWith(
                          color: ink,
                        ),
                      ),
                      if (warn)
                        Text(
                          'Don’t miss twice.',
                          style: theme.textTheme.bodySmall!.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: '${habit.name}: missed',
                  isSelected: mark == false,
                  onPressed: () => set(mark == false ? null : false),
                  style: IconButton.styleFrom(
                    foregroundColor: mark == false
                        ? theme.colorScheme.onErrorContainer
                        : ink.withValues(alpha: 0.7),
                    backgroundColor: mark == false
                        ? theme.colorScheme.errorContainer
                        : null,
                  ),
                  icon: const Icon(Icons.close_rounded),
                ),
                const SizedBox(width: 4),
                IconButton.filled(
                  tooltip: '${habit.name}: done',
                  isSelected: done,
                  onPressed: () => set(done ? null : true),
                  style: IconButton.styleFrom(
                    iconButtonWidth: IconButtonWidthVariant.wide,
                    foregroundColor: done
                        ? marks.onDone
                        : theme.colorScheme.onSurfaceVariant,
                    backgroundColor: done
                        ? marks.done
                        : theme.colorScheme.surfaceContainerHighest,
                  ),
                  icon: const Icon(Icons.check_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _pickDay(BuildContext context) {
  final store = StoreScope.read(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _DayPicker(store: store),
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
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${months[_month.month - 1]} ${_month.year}',
                    style: Theme.of(context).textTheme.titleLargeEmphasized,
                  ),
                ),
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: () => _move(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: _month.isBefore(last) ? () => _move(1) : null,
                  icon: const Icon(Icons.chevron_right_rounded),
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
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}
