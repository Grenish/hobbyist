import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../data/day.dart';
import '../data/reminders.dart';
import '../data/store.dart';
import '../shared/habit_icons.dart';
import '../shared/reminders.dart';
import 'theme.dart';
import 'widgets.dart';

IconData _iconFor(Reminder r, Store store) => switch (r.kind) {
  ReminderKind.day => CupertinoIcons.checkmark_circle_fill,
  ReminderKind.review => CupertinoIcons.square_pencil_fill,
  ReminderKind.habit => iconOf(reminderHabit(r, store.data)?.icon ?? 'star'),
};

/// The reminders, each with a switch and opening its editor.
class ReminderList extends StatelessWidget {
  const ReminderList({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final reminders = store.data.reminders;
    return ReminderCheck(
      builder: (context, trouble) => Rows(
        indent: 54,
        children: [
          if (trouble == Trouble.blocked)
            RowItem(
              leading: Icon(
                CupertinoIcons.bell_slash_fill,
                color: color(context, CupertinoColors.systemRed),
              ),
              title: 'Notifications are off',
              subtitle: 'Turn them on in Settings.',
              onTap: store.device.openNotificationSettings,
            ),
          for (final r in reminders)
            RowItem(
              key: ValueKey(r.id),
              leading: Icon(
                _iconFor(r, store),
                color: color(
                  context,
                  r.on ? accent : CupertinoColors.systemGrey,
                ),
              ),
              title: reminderName(r, store.data),
              subtitle:
                  '${clock(context, r.hour, r.minute)}, ${reminderDays(r)}',
              trailing: GlassSwitch(
                value: r.on,
                useOwnLayer: true,
                activeColor: color(context, doneColor),
                semanticLabel: reminderName(r, store.data),
                onChanged: (on) => saveReminder(store, r.copyWith(on: on)),
              ),
              onTap: () => push(context, ReminderPage(reminder: r)),
            ),
          if (reminders.length < maxReminders)
            RowItem(
              leading: Icon(CupertinoIcons.add, color: color(context, accent)),
              title: 'Add a reminder',
              titleColor: accent,
              subtitle: reminders.isEmpty
                  ? 'For one habit, the whole day or your review.'
                  : null,
              chevron: false,
              onTap: () => push(context, const ReminderPage()),
            ),
        ],
      ),
    );
  }
}

/// Edits [reminder], or creates one when it is null.
class ReminderPage extends StatefulWidget {
  const ReminderPage({super.key, this.reminder});
  final Reminder? reminder;

  @override
  State<ReminderPage> createState() => _ReminderPageState();
}

class _ReminderPageState extends State<ReminderPage> {
  late Reminder _draft =
      widget.reminder ?? newReminder(StoreScope.read(context));
  late final _message = TextEditingController(text: widget.reminder?.message);

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _toggleDay(int day) {
    final days = {..._draft.days};
    if (!days.remove(day)) days.add(day);
    // A reminder without days would never show.
    if (days.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _draft = _draft.copyWith(days: days));
  }

  void _save() {
    final store = StoreScope.read(context);
    Navigator.of(context).pop();
    saveReminder(
      store,
      _draft.copyWith(message: _message.text.trim(), on: true),
    );
  }

  void _remove() {
    final store = StoreScope.read(context);
    Navigator.of(context).pop();
    store.removeReminder(_draft.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);

    Widget choice(Reminder r) {
      final selected = r.kind == _draft.kind && r.habitId == _draft.habitId;
      return Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: RowItem(
          leading: Icon(_iconFor(r, store), color: color(context, accent)),
          title: reminderName(r, store.data),
          chevron: false,
          trailing: selected
              ? Icon(
                  CupertinoIcons.checkmark_alt,
                  size: 22,
                  color: color(context, accent),
                )
              : const SizedBox(width: 22),
          onTap: () => setState(() => _draft = r),
        ),
      );
    }

    return DetailPage(
      title: widget.reminder == null ? 'New reminder' : 'Edit reminder',
      children: [
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: SizedBox(
            height: 180,
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.time,
              use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
              initialDateTime: DateTime(2024, 1, 1, _draft.hour, _draft.minute),
              onDateTimeChanged: (t) => setState(
                () => _draft = _draft.copyWith(hour: t.hour, minute: t.minute),
              ),
            ),
          ),
        ),
        if (_draft.kind == ReminderKind.review)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Text(
              'Every Sunday, until that week’s review is done.',
              style: Type.subhead.quiet(context),
            ),
          )
        else ...[
          const SectionTitle('Days'),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                for (var d = 1; d <= 7; d++)
                  Expanded(
                    child: _DayButton(
                      label: dayLetters[d - 1],
                      name: weekdays[d - 1],
                      selected: _draft.days.contains(d),
                      onTap: () => _toggleDay(d),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SectionTitle('Remind me about'),
        Rows(
          indent: 54,
          children: [
            choice(_draft.about(ReminderKind.day)),
            for (final h in store.habits)
              choice(_draft.about(ReminderKind.habit, h.id)),
            choice(_draft.about(ReminderKind.review)),
          ],
        ),
        const SectionTitle('Message'),
        PanelField(
          controller: _message,
          hint: wordsFor(_draft.copyWith(message: ''), store.data).$1,
          maxLines: 1,
          maxLength: 80,
        ),
        const SizedBox(height: 28),
        MainButton(
          label: widget.reminder == null ? 'Add reminder' : 'Save reminder',
          onTap: _save,
        ),
        if (widget.reminder != null) ...[
          const SizedBox(height: 8),
          CupertinoButton(
            onPressed: _remove,
            child: Text(
              'Remove reminder',
              style: Type.body.copyWith(
                color: CupertinoColors.systemRed.resolveFrom(context),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.label,
    required this.name,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: name,
    button: true,
    selected: selected,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected
                  ? color(context, accent)
                  : color(context, CupertinoColors.tertiarySystemFill),
            ),
            child: Text(
              label,
              style: Type.headline.copyWith(
                color: selected
                    ? color(context, cardColor)
                    : CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
