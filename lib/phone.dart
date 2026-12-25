import 'dart:convert';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:home_widget/home_widget.dart';
import 'package:timezone/timezone.dart' as tz;

import 'data/day.dart';
import 'data/device.dart';
import 'data/models.dart';
import 'data/reminders.dart';
import 'data/storage.dart';
import 'data/store.dart';

// Names shared with the native code: Shared.kt on Android, TodayState.swift on
// iOS.
const _group = 'group.com.grenish.hobbyist';
const _stateKey = 'state';
const _ticksKey = 'ticks';
const _done = 'done';
const _habitCategory = 'habit';

const _widgetNames = {
  PhoneWidget.today: 'TodayWidget',
  PhoneWidget.sprout: 'SproutWidget',
};

/// Lets code running without the app's screen find the app, if it is open.
const _port = 'hobbyist.sync';

final _notifications = FlutterLocalNotificationsPlugin();

bool get _android => defaultTargetPlatform == TargetPlatform.android;

/// The real [Device], on Android and iOS.
class Phone extends Device {
  const Phone();

  static const _ready = Phone();

  /// Call once before opening the store.
  static Future<Device> connect() async {
    try {
      await HomeWidget.setAppGroupId(_group);
      await _notifications.initialize(
        settings: InitializationSettings(
          android: const AndroidInitializationSettings('ic_sprout'),
          // Nothing is asked here: that waits for the first reminder.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
            notificationCategories: [
              DarwinNotificationCategory(
                _habitCategory,
                actions: [DarwinNotificationAction.plain(_done, 'Done')],
              ),
            ],
          ),
        ),
        onDidReceiveNotificationResponse: _tapped,
        // On iOS the app delegate handles Done itself.
        onDidReceiveBackgroundNotificationResponse: _android
            ? notificationDone
            : null,
      );
      if (_android) {
        await HomeWidget.registerInteractivityCallback(widgetTicked);
      }
      return _ready;
    } on Object catch (e) {
      debugPrint('Hobbyist: no widgets or reminders here: $e');
      return const Device();
    }
  }

  static Store? _store;

  /// Hands taps on notifications and widgets to [store] from now on.
  static Future<void> attach(Store store) async {
    _store = store;
    final port = ReceivePort()
      ..listen((reply) {
        (reply as SendPort).send(null);
        store.sync();
      });
    IsolateNameServer.removePortNameMapping(_port);
    IsolateNameServer.registerPortWithName(port.sendPort, _port);
    try {
      HomeWidget.launches<Opening>((_) => const Opening())
          .listen((o) => store.opening.value = o);
      final launch = await _notifications.getNotificationAppLaunchDetails();
      if (launch != null &&
          launch.didNotificationLaunchApp &&
          launch.notificationResponse != null) {
        _tapped(launch.notificationResponse!);
      }
    } on Object catch (e) {
      debugPrint('Hobbyist: could not read what opened the app: $e');
    }
    await store.sync();
  }

  static void _tapped(NotificationResponse response) {
    final what = _Payload.read(response.payload);
    if (what == null || response.actionId != null) return;
    _store?.opening.value = Opening(
      review: what.kind == ReminderKind.review.name ? parseDay(what.day) : null,
    );
  }

  @override
  Future<void> publish(AppData data, DateTime today) async {
    await HomeWidget.saveWidgetData(
      _stateKey,
      jsonEncode(widgetState(data, today)),
    );
    await _redrawWidgets();
    await _schedule(data);
  }

  @override
  Future<String?> readTicks() => HomeWidget.getWidgetData<String>(_ticksKey);

  @override
  Future<void> clearTicks(String seen) async {
    if (await readTicks() == seen) {
      await HomeWidget.saveWidgetData<String>(_ticksKey, null);
    }
  }

  IOSFlutterLocalNotificationsPlugin? get _onIos => _notifications
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> canNotify() async => _android
      ? await _onAndroid?.areNotificationsEnabled() ?? false
      : (await _onIos?.checkPermissions())?.isEnabled ?? false;

  @override
  Future<bool> askToNotify() async => _android
      ? await _onAndroid?.requestNotificationsPermission() ?? false
      : await _onIos?.requestPermissions(alert: true, sound: true) ?? false;

  @override
  Future<void> openNotificationSettings() =>
      _notifications.openAppNotificationSettings();

  @override
  Future<bool> isPunctual() => _exact();

  @override
  Future<void> askToBePunctual() async =>
      _onAndroid?.requestExactAlarmsPermission();

  @override
  Future<bool> canPinWidgets() async =>
      _android && (await HomeWidget.isRequestPinWidgetSupported() ?? false);

  @override
  Future<void> pinWidget(PhoneWidget widget) =>
      HomeWidget.requestPinWidget(qualifiedAndroidName: _androidName(widget));
}

AndroidFlutterLocalNotificationsPlugin? get _onAndroid => _notifications
    .resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin
    >();

Future<bool> _exact() async =>
    !_android || (await _onAndroid?.canScheduleExactNotifications() ?? false);

String _androidName(PhoneWidget w) => 'com.grenish.hobbyist.${_widgetNames[w]}';

Future<void> _redrawWidgets() async {
  for (final w in PhoneWidget.values) {
    await HomeWidget.updateWidget(
      qualifiedAndroidName: _androidName(w),
      iOSName: _widgetNames[w],
    );
  }
}

/// What a notification carries, to know it by later.
class _Payload {
  const _Payload(this.kind, this.day, this.habit);
  final String kind;
  final String day;
  final String? habit;

  static String write(Nudge n, {required bool exact}) => jsonEncode({
    'kind': n.reminder.kind.name,
    'day': n.day.key,
    'habit': ?n.reminder.habitId,
    // Differs when the time of day or the phone's time zone does.
    'at': n.at.millisecondsSinceEpoch,
    if (exact) 'exact': true,
  });

  static _Payload? read(String? json) {
    try {
      final j = jsonDecode(json!) as Map;
      return _Payload(
        j['kind'] as String,
        j['day'] as String,
        j['habit'] as String?,
      );
    } on Object {
      return null;
    }
  }
}

/// Changes only what differs from what is already scheduled.
Future<void> _schedule(AppData data) async {
  final exact = await _exact();
  final wanted = {for (final n in nudges(data, DateTime.now())) n.id: n};
  for (final p in await _notifications.pendingNotificationRequests()) {
    final n = wanted[p.id];
    if (n != null &&
        n.title == p.title &&
        (n.body ?? '') == (p.body ?? '') &&
        _Payload.write(n, exact: exact) == p.payload) {
      wanted.remove(p.id);
    } else {
      await _notifications.cancel(id: p.id);
    }
  }
  for (final n in wanted.values) {
    final habit = n.reminder.kind == ReminderKind.habit;
    await _notifications.zonedSchedule(
      id: n.id,
      title: n.title,
      body: n.body,
      payload: _Payload.write(n, exact: exact),
      // An instant is all the phone needs; Dart has worked out the time zone.
      scheduledDate: tz.TZDateTime.from(n.at, tz.UTC),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'reminders',
          'Reminders',
          channelDescription: 'The reminders you set in Hobbyist',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          color: const Color(0xFF7C5CF0),
          largeIcon: const DrawableResourceAndroidBitmap('sprout_wave'),
          styleInformation: BigTextStyleInformation(n.body ?? ''),
          actions: [if (habit) const AndroidNotificationAction(_done, 'Done')],
        ),
        iOS: DarwinNotificationDetails(
          categoryIdentifier: habit ? _habitCategory : null,
        ),
      ),
    );
  }
}

/// Runs when Done is tapped on a notification, on Android. The app itself may
/// not be running.
@pragma('vm:entry-point')
Future<void> notificationDone(NotificationResponse response) async {
  final what = _Payload.read(response.payload);
  if (response.actionId != _done || what?.habit == null) return;
  _startBackground();
  final ticks = await HomeWidget.getWidgetData<String>(_ticksKey);
  await HomeWidget.saveWidgetData(
    _ticksKey,
    addTick(ticks, what!.day, what.habit!, true),
  );
  await _redrawWidgets();
  await _afterTick();
}

/// Runs after a habit was ticked on a widget, on Android.
@pragma('vm:entry-point')
Future<void> widgetTicked(Uri? uri) async {
  _startBackground();
  await _afterTick();
}

void _startBackground() {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
}

/// The app saves the ticks if it is open. If not they wait, as only the app
/// writes the save file, but today's reminders already have to know.
Future<void> _afterTick() async {
  if (await _appIsOpen()) return;
  final data = await FileStorage().read(AppData.fromJson);
  if (data == null) return;
  final ticks = await HomeWidget.getWidgetData<String>(_ticksKey);
  data.applyTicks(decodeTicks(ticks), dayOf(DateTime.now()));
  await _schedule(data);
}

/// Asks the app to take in the ticks. The name outlives a closed app, so only
/// an answer counts.
Future<bool> _appIsOpen() async {
  final app = IsolateNameServer.lookupPortByName(_port);
  if (app == null) return false;
  final reply = ReceivePort();
  app.send(reply.sendPort);
  return reply.first
      .then((_) => true)
      .timeout(const Duration(seconds: 1), onTimeout: () => false)
      .whenComplete(reply.close);
}
