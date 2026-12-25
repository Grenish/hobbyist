import 'package:flutter/widgets.dart';

import '../data/reminders.dart';
import '../data/store.dart';

/// `19:00` or `7:00 PM`, as the phone is set.
String clock(BuildContext context, int hour, int minute) {
  final mm = minute.toString().padLeft(2, '0');
  if (MediaQuery.alwaysUse24HourFormatOf(context)) {
    return '${hour.toString().padLeft(2, '0')}:$mm';
  }
  return '${(hour + 11) % 12 + 1}:$mm ${hour < 12 ? 'AM' : 'PM'}';
}

/// The first letters of the week, for the day buttons.
const dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// A new reminder before anything is changed on it.
Reminder newReminder(Store store) =>
    Reminder(id: store.freeReminderId, kind: ReminderKind.day, hour: 20);

/// Saves [reminder], after asking for permission if it is going to need it.
Future<void> saveReminder(Store store, Reminder reminder) async {
  try {
    if (reminder.on && !await store.device.canNotify()) {
      await store.device.askToNotify();
    }
  } finally {
    store.putReminder(reminder);
  }
}

/// What stands between a reminder and its time.
enum Trouble {
  none,

  /// The phone keeps our notifications quiet.
  blocked,

  /// They come, but maybe late.
  late,
}

/// Tells [builder] what is wrong with the reminders, if any are on. Looks again
/// when the app comes back, for example from the phone's settings.
class ReminderCheck extends StatefulWidget {
  const ReminderCheck({super.key, required this.builder});
  final Widget Function(BuildContext context, Trouble trouble) builder;

  @override
  State<ReminderCheck> createState() => _ReminderCheckState();
}

class _ReminderCheckState extends State<ReminderCheck> {
  Trouble _trouble = Trouble.none;
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _check);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    StoreScope.of(context);
    _check();
  }

  Future<void> _check() async {
    final store = StoreScope.read(context);
    final trouble = !store.data.reminders.any((r) => r.on)
        ? Trouble.none
        : !await store.device.canNotify()
        ? Trouble.blocked
        : !await store.device.isPunctual()
        ? Trouble.late
        : Trouble.none;
    if (mounted && trouble != _trouble) setState(() => _trouble = trouble);
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _trouble);
}
