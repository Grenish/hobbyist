import 'dart:io';
import 'dart:ui' show instantiateImageCodec;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hobby/data/day.dart';
import 'package:hobby/data/models.dart';
import 'package:hobby/data/reminders.dart';
import 'package:hobby/data/stats.dart';
import 'package:hobby/data/store.dart';
import 'package:hobby/main.dart';
import 'package:hobby/shared/sprout.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'fakes.dart';

/// A Sunday, so the review prompt is on screen too.
final now = DateTime(2027, 2, 14, 9);

const both = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

Future<Store> launch(
  WidgetTester tester, {
  bool fresh = false,
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = size * 3;
  tester.view.padding = const FakeViewPadding(top: 141, bottom: 102);
  tester.view.viewPadding = const FakeViewPadding(top: 141, bottom: 102);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final store = await Store.open(MemoryStorage(), now: () => now);
  if (!fresh) store.data = sampleData(dayOf(now));
  await tester.pumpWidget(HobbyistApp(store: store));
  await settle(tester);
  return store;
}

/// Glass keeps some tickers alive, so pumpAndSettle may never return.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tap(WidgetTester tester, Finder f) async {
  // Rows below the fold are not built yet.
  for (var i = 0; i < 8 && f.evaluate().isEmpty; i++) {
    await tester.drag(
      find.byType(Scrollable).hitTestable().first,
      const Offset(0, -200),
      warnIfMissed: false,
    );
    await settle(tester);
  }
  // To the middle: the bars cover the edges.
  await Scrollable.ensureVisible(tester.element(f.first), alignment: 0.5);
  await settle(tester);
  await tester.tap(f.first);
  await settle(tester);
}

/// Lets the delayed save finish, so no timer outlives the test.
Future<void> close(WidgetTester tester, Store store) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Material names its icon buttons with tooltips, the iOS side with semantics.
Finder iconButton(String label) =>
    defaultTargetPlatform == TargetPlatform.android
    ? find.byTooltip(label)
    : find.bySemanticsLabel(label);

void main() {
  testWidgets('onboarding leads to an empty Today', variant: both, (t) async {
    final store = await launch(t, fresh: true);
    expect(find.text('Grow a little\nevery day'), findsOneWidget);
    await tap(t, find.text('Continue'));
    expect(find.text('Your daily habits'), findsOneWidget);
    await tap(t, find.text('Reading (30 min)'));
    await t.enterText(find.byType(EditableText), 'Read a chapter');
    await settle(t);
    await tap(t, find.text('Save habit'));
    expect(find.text('Read a chapter'), findsOneWidget);
    await tap(t, find.text('Continue'));
    await tap(t, find.text('€'));
    await tap(t, find.text('Start today'));
    expect(find.text('Nothing logged yet'), findsOneWidget);
    expect(store.data.currency, '€');
    expect(store.data.onboarded, isTrue);
    expect(store.habits[2].name, 'Read a chapter');
    await close(t, store);
  });

  testWidgets('marking habits fills the day', variant: both, (t) async {
    final semantics = t.ensureSemantics();
    final store = await launch(t);
    expect(find.text('Nothing logged yet'), findsOneWidget);
    for (final h in store.habits) {
      await tap(t, find.text(h.name));
    }
    expect(find.text('Perfect day'), findsOneWidget);
    expect(store.data.scoreOn(store.today).perfect, isTrue);
    await tap(t, find.text('Exercise'));
    expect(find.text('1 to go'), findsOneWidget);
    expect(store.data.logOn(store.today).marks['exercise'], isNull);
    semantics.dispose();
    await close(t, store);
  });

  testWidgets('a review is saved and marked done', variant: both, (t) async {
    final store = await launch(t);
    await tap(t, find.text('It’s Sunday'));
    await t.enterText(find.byType(EditableText).first, 'Ran 10k');
    await settle(t);
    await t.scrollUntilVisible(
      find.text('Mark as done'),
      300,
      scrollable: find
          .ancestor(
            of: find.text('Biggest win'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tap(t, find.text('Mark as done'));
    final r = store.data.reviewFor(store.today);
    expect(r.answers[ReviewField.win], 'Ran 10k');
    expect(r.done, isTrue);
    expect(find.text('It’s Sunday'), findsNothing);
    await close(t, store);
  });

  testWidgets('a reminder is added, changed and removed', variant: both, (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    final store = await launch(t);
    await tap(t, iconButton('Settings'));
    await tap(t, find.text('Add a reminder'));
    expect(find.text('New reminder'), findsOneWidget);
    await tap(t, find.text('Exercise'));
    await tap(t, find.bySemanticsLabel('Sunday'));
    await tap(t, find.text('Message'));
    await t.enterText(find.byType(EditableText), 'Move!');
    await settle(t);
    await tap(t, find.text('Add reminder'));

    final r = store.data.reminders.single;
    expect(r.kind, ReminderKind.habit);
    expect(r.habitId, 'exercise');
    expect(r.days, {1, 2, 3, 4, 5, 6});
    expect(r.message, 'Move!');
    // The test phone never allows notifications.
    expect(find.text('Notifications are off'), findsOneWidget);

    await tap(t, find.textContaining('8:00 PM'));
    expect(find.text('Edit reminder'), findsOneWidget);
    await tap(t, find.text('Weekly review'));
    expect(find.bySemanticsLabel('Sunday'), findsNothing);
    await tap(t, find.text('Save reminder'));
    expect(store.data.reminders.single.kind, ReminderKind.review);
    await tap(t, find.textContaining('8:00 PM'));
    await tap(t, find.text('Remove reminder'));
    expect(store.data.reminders, isEmpty);
    semantics.dispose();
    await close(t, store);
  });

  testWidgets('a tapped notification opens the right page', variant: both, (
    t,
  ) async {
    final store = await launch(t);
    await tap(t, find.text('Rules'));
    await tap(t, find.text(rules.first.title));
    store.opening.value = Opening(review: store.today);
    await settle(t);
    expect(find.text('Biggest win'), findsOneWidget);
    store.opening.value = const Opening();
    await settle(t);
    expect(find.text('Biggest win'), findsNothing);
    expect(find.text('Nothing logged yet'), findsOneWidget);
    expect(store.opening.value, isNull);
    await close(t, store);
  });

  // An overflow or a layout exception anywhere fails these.
  for (final (name, size, scale, brightness) in [
    ('regular', const Size(390, 844), 1.0, Brightness.light),
    ('dark', const Size(430, 932), 1.0, Brightness.dark),
    ('small phone', const Size(320, 568), 1.0, Brightness.light),
    ('largest text', const Size(375, 667), 2.0, Brightness.light),
    ('landscape', const Size(844, 390), 1.0, Brightness.dark),
    ('tablet', const Size(1024, 1366), 1.0, Brightness.light),
  ]) {
    testWidgets('every screen lays out: $name', variant: both, (t) async {
      final store = await launch(
        t,
        size: size,
        textScale: scale,
        brightness: brightness,
      );
      Future<void> scrollThrough() async {
        for (var i = 0; i < 5; i++) {
          await t.dragFrom(
            Offset(size.width / 2, size.height * 0.6),
            Offset(0, -size.height * 0.4),
          );
          await settle(t);
        }
      }

      Future<void> back() async {
        t.state<NavigatorState>(find.byType(Navigator).first).pop();
        await settle(t);
      }

      await t.tap(iconButton('Pick a day').first);
      await settle(t);
      expect(find.text('February 2027'), findsOneWidget);
      await back();
      store.putReminder(
        const Reminder(
          id: 0,
          kind: ReminderKind.habit,
          habitId: 'reading',
          hour: 21,
          minute: 30,
          days: {1, 3, 5, 6},
        ),
      );
      await t.tap(iconButton('Settings').first);
      await settle(t);
      await scrollThrough();
      await back();
      await t.tap(iconButton('Settings').first);
      await settle(t);
      await tap(t, find.textContaining('9:30 PM'));
      expect(find.text('Edit reminder'), findsOneWidget);
      await scrollThrough();
      await back();
      await back();
      await scrollThrough();
      for (final tab in ['Progress', 'Reviews', 'Rules']) {
        await t.tap(find.text(tab).last, warnIfMissed: false);
        await settle(t);
        if (tab == 'Rules') {
          await t.tap(find.text(rules.first.title));
          await settle(t);
          expect(find.text('What to do'), findsOneWidget);
          await scrollThrough();
          await back();
        }
        await scrollThrough();
      }
      expect(store.today.weekday, DateTime.sunday);
      await close(t, store);
    });
  }

  testWidgets(
    'the small title appears on a short scroll after a zero-size first frame',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (t) async {
      final store = await launch(t, size: Size.zero);
      t.view.physicalSize = const Size(390, 844) * 3;
      await settle(t);
      await tap(t, find.text('Reviews'));
      final title = t
          .widget<GlassAppBar>(find.byType(GlassAppBar))
          .largeTitleController!;
      title.scrollController.jumpTo(60);
      await settle(t);
      expect(title.collapseProgress, 1);
      await close(t, store);
    },
  );

  /// Whether Sprout is off the ground or squashed.
  bool hopping(WidgetTester t) => t
      .widgetList<Transform>(
        find.descendant(
          of: find.byType(Sprout),
          matching: find.byType(Transform),
        ),
      )
      .any((w) => w.transform != Matrix4.identity());

  testWidgets(
    'Sprout hops when tapped or when a habit is added',
    variant: both,
    (t) async {
      final store = await launch(t, fresh: true);
      expect(hopping(t), isFalse);
      await t.tap(find.byType(Sprout));
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      expect(hopping(t), isTrue);
      await settle(t);
      expect(hopping(t), isFalse);

      await tap(t, find.text('Continue'));
      expect(find.text('5 of 8 habits'), findsOneWidget);
      store.addHabit('Draw', 'star');
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      expect(hopping(t), isTrue);
      expect(find.text('6 of 8 habits'), findsOneWidget);
      await close(t, store);
    },
  );

  for (final (name, size, scale, brightness) in [
    ('dark', const Size(390, 844), 1.0, Brightness.dark),
    ('small phone', const Size(320, 568), 1.0, Brightness.light),
    ('largest text', const Size(320, 700), 2.0, Brightness.light),
    ('landscape', const Size(844, 390), 1.0, Brightness.dark),
    ('tablet', const Size(1024, 1366), 1.0, Brightness.light),
  ]) {
    testWidgets('onboarding lays out: $name', variant: both, (t) async {
      final store = await launch(
        t,
        fresh: true,
        size: size,
        textScale: scale,
        brightness: brightness,
      );
      for (var page = 0; page < 3; page++) {
        for (var i = 0; i < 3; i++) {
          await t.dragFrom(
            Offset(size.width / 2, size.height * 0.6),
            Offset(0, -size.height * 0.4),
          );
          await settle(t);
        }
        await t.tap(find.text(page == 2 ? 'Start today' : 'Continue'));
        await settle(t);
      }
      expect(store.data.onboarded, isTrue);
      await close(t, store);
    });
  }

  testWidgets('Sprout stands still with reduced motion', variant: both, (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    final store = await launch(t, fresh: true);
    for (var page = 0; page < 3; page++) {
      final pictures = t.widgetList<Image>(
        find.descendant(of: find.byType(Sprout), matching: find.byType(Image)),
      );
      expect(
        (pictures.last.image as AssetImage).assetName,
        endsWith('${SproutPose.values[page].name}-still.webp'),
      );
      await t.tap(find.byType(Sprout));
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      expect(hopping(t), isFalse);
      await t.tap(find.text(page == 2 ? 'Start today' : 'Continue'));
      await settle(t);
    }
    await close(t, store);
  });

  test('every pose has all its pictures', () async {
    for (final pose in SproutPose.values) {
      for (final (image, frames) in [
        (pose.image(moving: true), 80),
        (pose.image(moving: false), 1),
        if (pose.shadow case final shadow?) (shadow, 1),
      ]) {
        final file = File(image.assetName);
        final codec = await instantiateImageCodec(file.readAsBytesSync());
        expect(codec.frameCount, frames, reason: file.path);
        final frame = (await codec.getNextFrame()).image;
        expect(
          frame.width / frame.height,
          closeTo(pose.aspect, 0.001),
          reason: file.path,
        );
      }
    }
  });
}
