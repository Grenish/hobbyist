import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../shared/habit_icons.dart';
import 'reminders.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    return DetailPage(
      title: 'Settings',
      children: [
        const SectionTitle('My habits'),
        const HabitList(),
        const SectionTitle('Reminders'),
        const ReminderList(),
        const SectionTitle('Widgets'),
        const WidgetList(),
        const SectionTitle('Currency'),
        ChoiceRow(
          values: currencies,
          selected: store.data.currency,
          label: (c) => c,
          onSelect: store.setCurrency,
        ),
        const SectionTitle('Appearance'),
        ChoiceRow(
          values: Look.values,
          selected: store.data.look,
          label: (l) => l.label,
          onSelect: store.setLook,
        ),
        const SectionTitle('Your data'),
        Segments(
          children: [
            const SegmentTile(
              title: 'Stored on this phone',
              subtitle:
                  'There is no account and nothing is uploaded. '
                  'Uninstalling Hobbyist deletes it.',
            ),
            SegmentTile(
              title: 'Erase everything',
              subtitle: 'Start again from the first screen.',
              leading: Icon(
                Icons.delete_outline_rounded,
                color: theme.colorScheme.error,
              ),
              onTap: () async {
                final sure = await confirm(
                  context,
                  title: 'Erase everything?',
                  message:
                      'Every logged day, review, promise and reminder will be deleted. '
                      'This cannot be undone.',
                  action: 'Erase',
                );
                if (!sure || !context.mounted) return;
                Navigator.of(context).popUntil((r) => r.isFirst);
                await store.eraseEverything();
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// A connected button group for a handful of options.
class ChoiceRow<T extends Object> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelect,
  });
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<T>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(0, 52),
        backgroundColor: Marks.of(context).card,
        selectedBackgroundColor: Theme.of(context).colorScheme.primary,
        selectedForegroundColor: Theme.of(context).colorScheme.onPrimary,
        side: BorderSide.none,
      ),
      segments: [
        for (final v in values) ButtonSegment(value: v, label: Text(label(v))),
      ],
      selected: {selected},
      onSelectionChanged: (s) => onSelect(s.single),
    ),
  );
}

/// The habits, each opening its editor, with room to add more.
class HabitList extends StatelessWidget {
  const HabitList({super.key, this.header});

  /// Goes on top, as part of the same card.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final habits = store.habits;
    return Segments(
      children: [
        ?header,
        for (final h in habits)
          SegmentTile(
            key: ValueKey(h.id),
            leading: Icon(iconOf(h.icon), color: scheme.primary),
            title: h.name,
            trailing: const Icon(Icons.edit_rounded, size: 20),
            onTap: () => push(context, HabitPage(habit: h)),
          ),
        if (habits.length < maxHabits)
          SegmentTile(
            leading: Icon(Icons.add_rounded, color: scheme.primary),
            title: 'Add a habit',
            onTap: () => push(context, const HabitPage()),
          ),
      ],
    );
  }
}

/// Edits [habit], or creates one when it is null.
class HabitPage extends StatefulWidget {
  const HabitPage({super.key, this.habit});
  final Habit? habit;

  @override
  State<HabitPage> createState() => _HabitPageState();
}

class _HabitPageState extends State<HabitPage> {
  late final _name = TextEditingController(text: widget.habit?.name);
  late String _icon = widget.habit?.icon ?? 'star';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final store = StoreScope.read(context);
    final habit = widget.habit;
    habit == null
        ? store.addHabit(_name.text, _icon)
        : store.editHabit(habit.id, _name.text, _icon);
    Navigator.pop(context);
  }

  Future<void> _remove() async {
    final store = StoreScope.read(context);
    final sure = await confirm(
      context,
      title: 'Remove “${widget.habit!.name}”?',
      message: store.data.onboarded
          ? 'It stops counting from today. Past days keep their scores.'
          : 'You can add it back whenever you like.',
      action: 'Remove',
    );
    if (!sure || !mounted) return;
    Navigator.pop(context);
    store.removeHabit(widget.habit!.id);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final store = StoreScope.of(context);
    return DetailPage(
      title: widget.habit == null ? 'New habit' : 'Edit habit',
      children: [
        const SizedBox(height: 8),
        TextField(
          controller: _name,
          autofocus: widget.habit == null,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Walk the dog'),
        ),
        const SectionTitle('Icon'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final key in habitIcons)
              IconButton.filledTonal(
                tooltip: key,
                isSelected: _icon == key,
                style: IconButton.styleFrom(
                  sizeVariant: ButtonSizeVariant.medium,
                  backgroundColor: _icon == key
                      ? scheme.primary
                      : Marks.of(context).card,
                  foregroundColor: _icon == key
                      ? scheme.onPrimary
                      : scheme.onSurfaceVariant,
                ),
                onPressed: () => setState(() => _icon = key),
                icon: Icon(iconOf(key)),
              ),
          ],
        ),
        const SizedBox(height: 32),
        ListenableBuilder(
          listenable: _name,
          builder: (context, _) => FilledButton(
            style: FilledButton.styleFrom(
              sizeVariant: ButtonSizeVariant.medium,
            ),
            onPressed: _name.text.trim().isEmpty ? null : _save,
            child: Text(widget.habit == null ? 'Add habit' : 'Save habit'),
          ),
        ),
        if (widget.habit != null && store.habits.length > 1) ...[
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(
              sizeVariant: ButtonSizeVariant.medium,
              foregroundColor: scheme.error,
            ),
            onPressed: _remove,
            child: const Text('Remove habit'),
          ),
        ],
      ],
    );
  }
}
