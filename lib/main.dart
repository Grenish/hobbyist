import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'android/app.dart';
import 'data/storage.dart';
import 'data/store.dart';
import 'ios/app.dart';
import 'phone.dart';
import 'shared/visuals.dart';

/// `flutter run --dart-define=PREVIEW_IOS=true` shows the iPhone design on any
/// device. Debug builds only.
const _previewIos = bool.fromEnvironment('PREVIEW_IOS');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kDebugMode && _previewIos) {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  }
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    await LiquidGlassWidgets.initialize();
  }
  final store = await Store.open(FileStorage(), device: await Phone.connect());
  runApp(HobbyistApp(store: store));
  await Phone.attach(store);
}

class HobbyistApp extends StatelessWidget {
  const HobbyistApp({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) => StoreLifecycle(
    onResume: store.sync,
    onLeave: store.flush,
    child: StoreScope(
      store: store,
      child: defaultTargetPlatform == TargetPlatform.iOS
          ? const IosApp()
          : const AndroidApp(),
    ),
  );
}
