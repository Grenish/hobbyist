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

/// Saves [reminder], and asks for permission if it is going to need it.
Future<void> saveReminder(Store store, Reminder reminder) async {
  store.putReminder(reminder);
  if (!reminder.on || await store.device.canNotify()) return;
  await store.device.askToNotify();
}

/// Tells [builder] whether the phone keeps our reminders quiet. Looks again
/// when the app comes back, for example from the phone's settings.
class NotifyCheck extends StatefulWidget {
  const NotifyCheck({super.key, required this.builder});
  final Widget Function(BuildContext context, bool blocked) builder;

  @override
  State<NotifyCheck> createState() => _NotifyCheckState();
}

class _NotifyCheckState extends State<NotifyCheck> {
  bool _blocked = false;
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
    final blocked =
        store.data.reminders.any((r) => r.on) &&
        !await store.device.canNotify();
    if (mounted && blocked != _blocked) setState(() => _blocked = blocked);
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _blocked);
}
