import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/device.dart';
import '../data/reminders.dart';
import '../data/store.dart';
import '../shared/habit_icons.dart';
import '../shared/reminders.dart';
import 'theme.dart';
import 'widgets.dart';

IconData _iconFor(Reminder r, Store store) => switch (r.kind) {
  ReminderKind.day => Icons.checklist_rounded,
  ReminderKind.review => Icons.rate_review_rounded,
  ReminderKind.habit => iconOf(reminderHabit(r, store.data)?.icon ?? 'star'),
};

/// The reminders, each with a switch and opening its editor.
class ReminderList extends StatelessWidget {
  const ReminderList({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final reminders = store.data.reminders;
    return ReminderCheck(
      builder: (context, trouble) => Segments(
        children: [
          if (trouble == Trouble.blocked)
            SegmentTile(
              color: scheme.errorContainer,
              leading: Icon(
                Icons.notifications_off_rounded,
                color: scheme.onErrorContainer,
              ),
              title: 'Notifications are off',
              subtitle: 'Turn them on in your phone’s settings.',
              onTap: store.device.openNotificationSettings,
            ),
          if (trouble == Trouble.late)
            SegmentTile(
              color: scheme.tertiaryContainer,
              leading: Icon(
                Icons.alarm_rounded,
                color: scheme.onTertiaryContainer,
              ),
              title: 'Reminders may come late',
              subtitle: 'Allow exact alarms to get them on time.',
              onTap: store.device.askToBePunctual,
            ),
          for (final r in reminders)
            SegmentTile(
              key: ValueKey(r.id),
              leading: Icon(
                _iconFor(r, store),
                color: r.on ? scheme.primary : scheme.onSurfaceVariant,
              ),
              title: reminderName(r, store.data),
              subtitle:
                  '${clock(context, r.hour, r.minute)}, ${reminderDays(r)}',
              trailing: Semantics(
                label: reminderName(r, store.data),
                child: Switch(
                  value: r.on,
                  onChanged: (on) => saveReminder(store, r.copyWith(on: on)),
                ),
              ),
              onTap: () => push(context, ReminderPage(reminder: r)),
            ),
          if (reminders.length < maxReminders)
            SegmentTile(
              leading: Icon(Icons.add_rounded, color: scheme.primary),
              title: 'Add a reminder',
              subtitle: reminders.isEmpty
                  ? 'For one habit, the whole day or your review.'
                  : null,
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

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _draft.hour, minute: _draft.minute),
    );
    if (time == null || !mounted) return;
    setState(
      () => _draft = _draft.copyWith(hour: time.hour, minute: time.minute),
    );
  }

  void _toggleDay(int day) {
    final days = {..._draft.days};
    if (!days.remove(day)) days.add(day);
    // A reminder without days would never show.
    if (days.isNotEmpty) setState(() => _draft = _draft.copyWith(days: days));
  }

  void _save() {
    final store = StoreScope.read(context);
    Navigator.pop(context);
    saveReminder(
      store,
      _draft.copyWith(message: _message.text.trim(), on: true),
    );
  }

  void _remove() {
    final store = StoreScope.read(context);
    Navigator.pop(context);
    store.removeReminder(_draft.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget choice(Reminder r) {
      final selected = r.kind == _draft.kind && r.habitId == _draft.habitId;
      return Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: SegmentTile(
          color: selected ? scheme.primaryContainer : null,
          leading: Icon(
            _iconFor(r, store),
            color: selected ? scheme.onPrimaryContainer : scheme.primary,
          ),
          title: reminderName(r, store.data),
          trailing: selected
              ? Icon(Icons.check_rounded, color: scheme.onPrimaryContainer)
              : const SizedBox(width: 24),
          onTap: () => setState(() => _draft = r),
        ),
      );
    }

    return DetailPage(
      title: widget.reminder == null ? 'New reminder' : 'Edit reminder',
      children: [
        const SizedBox(height: 8),
        Segment(
          onTap: _pickTime,
          color: scheme.primaryContainer,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  clock(context, _draft.hour, _draft.minute),
                  style: theme.textTheme.displayMediumEmphasized!.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
              Icon(Icons.schedule_rounded, color: scheme.onPrimaryContainer),
            ],
          ),
        ),
        if (_draft.kind == ReminderKind.review)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: Text(
              'Every Sunday, until that week’s review is done.',
              style: theme.textTheme.bodyMedium,
            ),
          )
        else ...[
          const SectionTitle('Days'),
          Row(
            children: [
              for (var d = 1; d <= 7; d++) ...[
                if (d > 1) const SizedBox(width: 6),
                Expanded(
                  child: _DayButton(
                    label: dayLetters[d - 1],
                    name: weekdays[d - 1],
                    selected: _draft.days.contains(d),
                    onTap: () => _toggleDay(d),
                  ),
                ),
              ],
            ],
          ),
        ],
        const SectionTitle('Remind me about'),
        Segments(
          children: [
            choice(_draft.about(ReminderKind.day)),
            for (final h in store.habits)
              choice(_draft.about(ReminderKind.habit, h.id)),
            choice(_draft.about(ReminderKind.review)),
          ],
        ),
        const SectionTitle('Message'),
        TextField(
          controller: _message,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: wordsFor(_draft.copyWith(message: ''), store.data).$1,
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          style: FilledButton.styleFrom(sizeVariant: ButtonSizeVariant.medium),
          onPressed: _save,
          child: Text(
            widget.reminder == null ? 'Add reminder' : 'Save reminder',
          ),
        ),
        if (widget.reminder != null) ...[
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(
              sizeVariant: ButtonSizeVariant.medium,
              foregroundColor: scheme.error,
            ),
            onPressed: _remove,
            child: const Text('Remove reminder'),
          ),
        ],
      ],
    );
  }
}

/// Round when off, a softer square when on, as the expressive toggles are.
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(selected ? 14 : 24),
    );
    return Semantics(
      label: name,
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? scheme.primary : Marks.of(context).card,
        shape: shape,
        animateColor: true,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Center(
              child: Text(
                label,
                style: theme.textTheme.titleMediumEmphasized!.copyWith(
                  color: selected ? scheme.onPrimary : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts a widget on the home screen, or says how where the launcher can't.
class WidgetList extends StatefulWidget {
  const WidgetList({super.key});

  @override
  State<WidgetList> createState() => _WidgetListState();
}

class _WidgetListState extends State<WidgetList> {
  late final _canPin = StoreScope.read(context).device.canPinWidgets();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final device = StoreScope.of(context).device;
    return FutureBuilder(
      future: _canPin,
      builder: (context, canPin) => Segments(
        children: canPin.data ?? false
            ? [
                for (final (widget, icon, title, subtitle) in [
                  (
                    PhoneWidget.today,
                    Icons.checklist_rounded,
                    'Today’s list',
                    'Tick off habits without opening the app.',
                  ),
                  (
                    PhoneWidget.sprout,
                    Icons.eco_rounded,
                    'Sprout',
                    'Cheers up as your day fills in.',
                  ),
                ])
                  SegmentTile(
                    leading: Icon(icon, color: scheme.primary),
                    title: title,
                    subtitle: subtitle,
                    trailing: const Icon(Icons.add_rounded),
                    onTap: () => device.pinWidget(widget),
                  ),
              ]
            : const [
                SegmentTile(
                  title: 'Add one to your home screen',
                  subtitle:
                      'Touch and hold an empty spot, choose Widgets, then '
                      'look for Hobbyist.',
                ),
              ],
      ),
    );
  }
}
