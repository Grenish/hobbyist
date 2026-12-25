# Hobbyist

A daily habit tracker with a weekly review, for Android and iOS. It covers the
"2027 Personal Growth Tracker" spreadsheet: a daily log, a dashboard, Sunday
reviews and ten rules. Everything is saved in one file on the device.

- `lib/data`: habits, scores, streaks and storage, shared by both platforms
- `lib/android`: the Material 3 Expressive design
- `lib/ios`: the Liquid Glass design, drawn with `liquid_glass_widgets`
- `lib/phone.dart`: notifications, and what the home screen widgets are told
- `lib/shared`: rings, calendar, charts and Sprout, the onboarding character
- `tool/sprout`: the Blender script Sprout is rendered with. Run
  `tool/sprout/build.sh` after changing it to renew `assets/sprout`
  and the app icons

## Widgets and reminders

There are two widgets: Today, a list to tick habits off on, and Sprout, who
cheers up as the day fills in and also fits the iPhone's Lock Screen. They are
native: `Widgets.kt` on Android and `ios/HobbyistWidgets` on iOS (17 or newer).

The app hands them its state as JSON (`widgetState` in `lib/data/device.dart`).
They work out today from that on their own, so a new day starts without the app.
Ticks made outside the app wait in a second value until the app saves them; only
the app writes the save file. `test/widget_cases.json` holds cases that the Dart,
Kotlin and Swift sides must all agree on.

Reminders are ordinary local notifications, set for the coming days each time
something changes. One that is already done is taken back. Android holds them back
by up to an hour unless the user allows exact alarms; Settings offers that.

## Run on a phone or emulator

Connect an Android device or start an Android emulator. For iOS, use a Mac
with Xcode and connect an iPhone or start the iOS Simulator.

```sh
flutter pub get
flutter devices
flutter run
```

If multiple devices are available, use `flutter run -d <device-id>`.

To see the iOS design on an Android device (debug builds only):

```sh
flutter run --dart-define=PREVIEW_IOS=true
```

## Check the project

```sh
flutter analyze
flutter test
(cd android && ./gradlew :app:testDebugUnitTest)
```

## iOS build on GitHub Actions

The [iOS workflow](.github/workflows/ios.yml) runs on pull requests, pushes
to `main`, version tags, and manual runs from the Actions tab. It runs analysis
and tests, then builds an unsigned iOS release on macOS. A second job puts the
widgets on a simulator's Home Screen, ticks a habit, answers a reminder, and
keeps pictures of it all as `simulator-pictures`.

The app is under Artifacts at the bottom of the run's page for seven days, as
`hobbyist-ios-unsigned`. Installing it on an iPhone or distributing it through
TestFlight requires Apple signing and provisioning. The widgets only see the
app's data if both are signed with the `group.com.grenish.hobbyist` app group.

## Release a version

1. Raise `version` in `pubspec.yaml`, including the number after the `+`.
2. Build the Android app:

   ```sh
   flutter build apk --release --target-platform android-arm,android-arm64
   ```

3. Create a release tagged `v` plus the version, and attach the APK as
   `hobbyist-release-v<version>.apk`. The iOS workflow adds the unsigned
   `hobbyist-release-v<version>.ipa` a few minutes later.

The Android release key is not in this repository. `android/key.properties`
points to it with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`.
Without that file, release builds use the debug key and must not be published.
