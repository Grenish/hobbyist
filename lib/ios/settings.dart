import 'package:cupertino_ui/cupertino_ui.dart';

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
    return DetailPage(
      title: 'Settings',
      children: [
        const SectionTitle('My habits'),
        const HabitList(),
        const SectionTitle('Reminders'),
        const ReminderList(),
        const SectionTitle('Widgets'),
        const Rows(
          children: [
            RowItem(
              title: 'Add one to your Home Screen',
              subtitle:
                  'Touch and hold an empty spot, tap Edit, then Add Widget, '
                  'and look for Hobbyist. The Lock Screen has them too.',
            ),
          ],
        ),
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
        Rows(
          children: [
            const RowItem(
              title: 'Stored on this device',
              subtitle:
                  'There is no account and nothing is uploaded by the app. '
                  'Deleting Hobbyist deletes it.',
            ),
            RowItem(
              title: 'Erase everything',
              titleColor: CupertinoColors.systemRed,
              chevron: false,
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

/// The habits, each opening its editor, with room to add more.
class HabitList extends StatelessWidget {
  const HabitList({super.key, this.header});

  /// Goes on top, as part of the same card.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final habits = StoreScope.of(context).habits;
    return Rows(
      indent: 54,
      children: [
        ?header,
        for (final h in habits)
          RowItem(
            key: ValueKey(h.id),
            leading: Icon(iconOf(h.icon), color: color(context, accent)),
            title: h.name,
            onTap: () => push(context, HabitPage(habit: h)),
          ),
        if (habits.length < maxHabits)
          RowItem(
            leading: Icon(CupertinoIcons.add, color: color(context, accent)),
            title: 'Add a habit',
            titleColor: accent,
            chevron: false,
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
    Navigator.of(context).pop();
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
    Navigator.of(context).pop();
    store.removeHabit(widget.habit!.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return DetailPage(
      title: widget.habit == null ? 'New habit' : 'Edit habit',
      children: [
        PanelField(
          controller: _name,
          hint: 'Walk the dog',
          maxLines: 1,
          maxLength: 40,
          autofocus: widget.habit == null,
        ),
        const SectionTitle('Icon'),
        Panel(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final key in habitIcons)
                Semantics(
                  label: key,
                  selected: _icon == key,
                  button: true,
                  excludeSemantics: true,
                  onTap: () => setState(() => _icon = key),
                  child: CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(64, 52),
                    borderRadius: BorderRadius.circular(16),
                    color: _icon == key
                        ? color(context, accent)
                        : color(context, CupertinoColors.tertiarySystemFill),
                    onPressed: () => setState(() => _icon = key),
                    child: Icon(
                      iconOf(key),
                      color: _icon == key
                          ? color(context, cardColor)
                          : CupertinoColors.label
                                .resolveFrom(context)
                                .withValues(alpha: 0.65),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        ListenableBuilder(
          listenable: _name,
          builder: (context, _) => MainButton(
            label: widget.habit == null ? 'Add habit' : 'Save habit',
            onTap: _name.text.trim().isEmpty ? null : _save,
          ),
        ),
        if (widget.habit != null && store.habits.length > 1) ...[
          const SizedBox(height: 8),
          CupertinoButton(
            onPressed: _remove,
            child: Text(
              'Remove habit',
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
