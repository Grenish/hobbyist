import 'package:cupertino_ui/cupertino_ui.dart';

import '../data/models.dart';
import '../shared/visuals.dart';

const accent = CupertinoDynamicColor.withBrightness(
  color: Color(0xFF2A5F9E),
  darkColor: Color(0xFF7DB4F5),
);
const doneColor = CupertinoDynamicColor.withBrightness(
  color: Color(0xFF1F8A4C),
  darkColor: Color(0xFF43C478),
);
const onDoneColor = CupertinoDynamicColor.withBrightness(
  color: Color(0xFFFFFFFF),
  darkColor: Color(0xFF00210D),
);
const todayColor = CupertinoDynamicColor.withBrightness(
  color: Color(0xFFE3A300),
  darkColor: Color(0xFFFFC83D),
);
const cardColor = CupertinoColors.secondarySystemGroupedBackground;
const pageColor = CupertinoColors.systemGroupedBackground;

Color color(BuildContext context, Color c) =>
    CupertinoDynamicColor.resolve(c, context);

CupertinoThemeData iosTheme(Look look) => CupertinoThemeData(
  brightness: switch (look) {
    Look.system => null,
    Look.light => Brightness.light,
    Look.dark => Brightness.dark,
  },
  primaryColor: accent,
  scaffoldBackgroundColor: pageColor,
);

/// The iOS text styles this app uses, at their default sizes.
abstract final class Type {
  static const title1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.36,
    height: 34 / 28,
  );
  static const title2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.26,
    height: 28 / 22,
  );
  static const headline = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.43,
    height: 22 / 17,
  );
  static const body = TextStyle(
    fontSize: 17,
    letterSpacing: -0.43,
    height: 22 / 17,
  );
  static const subhead = TextStyle(
    fontSize: 15,
    letterSpacing: -0.23,
    height: 20 / 15,
  );
  static const footnote = TextStyle(
    fontSize: 13,
    letterSpacing: -0.08,
    height: 18 / 13,
  );
}

extension Inks on TextStyle {
  TextStyle ink(BuildContext context) =>
      copyWith(color: CupertinoColors.label.resolveFrom(context));
  TextStyle quiet(BuildContext context) => copyWith(
    // secondaryLabel is too faint for small text on a grouped background.
    color: CupertinoColors.label.resolveFrom(context).withValues(alpha: 0.65),
  );
}

VisualStyle visualsOf(BuildContext context) => VisualStyle(
  done: color(context, doneColor),
  onDone: color(context, onDoneColor),
  track: color(context, CupertinoColors.systemGrey5),
  today: color(context, todayColor),
  ink: CupertinoColors.label.resolveFrom(context),
  quiet: CupertinoColors.label.resolveFrom(context).withValues(alpha: 0.65),
  label: Type.footnote,
);
