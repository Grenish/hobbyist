# Hobbyist

A daily habit tracker with a weekly review, for Android and iOS. It covers the
"2027 Personal Growth Tracker" spreadsheet: a daily log, a dashboard, Sunday
reviews and ten rules. Everything is saved in one file on the device.

- `lib/data`: habits, scores, streaks and storage, shared by both platforms
- `lib/android`: the Material 3 Expressive design
- `lib/ios`: the Liquid Glass design, drawn with `liquid_glass_widgets`
- `lib/shared`: rings, calendar, charts and Sprout, the onboarding character
- `tool/sprout`: the Blender script Sprout is rendered with. Run
  `tool/sprout/build.sh` after changing it to renew `assets/sprout`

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
```

## iOS build on GitHub Actions

The [iOS workflow](.github/workflows/ios.yml) runs on pull requests, pushes
to `main`, and manual runs from the Actions tab. It runs analysis and tests,
then builds an unsigned iOS release on macOS.

Download `hobby-ios-unsigned` from a successful run within seven days.
The archive contains `Runner.app`. Installing on an iPhone or distributing
through TestFlight requires Apple signing and provisioning.
