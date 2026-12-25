import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../shared/visuals.dart';

// The spreadsheet's own colours: navy headers, a gold "today" and green for
// a habit that was done.
const _navy = Color(0xFF1F3A5F);
const _gold = Color(0xFFFFC83D);
const _green = Color(0xFF2E9E5B);

/// Colours with a fixed meaning: done, perfect day, today.
class Marks extends ThemeExtension<Marks> {
  const Marks({
    required this.done,
    required this.onDone,
    required this.doneSoft,
    required this.onDoneSoft,
    required this.perfect,
    required this.onPerfect,
    required this.today,
    required this.card,
  });

  final Color done;
  final Color onDone;
  final Color doneSoft;
  final Color onDoneSoft;
  final Color perfect;
  final Color onPerfect;
  final Color today;

  /// Cards are lighter than the page in both light and dark.
  final Color card;

  static Marks of(BuildContext context) =>
      Theme.of(context).extension<Marks>()!;

  @override
  Marks copyWith() => this;

  @override
  Marks lerp(Marks? other, double t) => t < 0.5 || other == null ? this : other;
}

ThemeData androidTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  ColorScheme from(Color seed, DynamicSchemeVariant variant) =>
      ColorScheme.fromSeed(
        seedColor: seed,
        brightness: brightness,
        dynamicSchemeVariant: variant,
      );
  // Vibrant turns this green neon, so it gets the calmer variant.
  final green = from(_green, DynamicSchemeVariant.tonalSpot);
  final gold = from(_gold, DynamicSchemeVariant.vibrant);
  final scheme = from(_navy, DynamicSchemeVariant.vibrant).copyWith(
    tertiary: gold.primary,
    onTertiary: gold.onPrimary,
    tertiaryContainer: gold.primaryContainer,
    onTertiaryContainer: gold.onPrimaryContainer,
  );

  final page = dark ? scheme.surface : scheme.surfaceContainer;
  final card = dark ? scheme.surfaceContainer : scheme.surfaceContainerLowest;

  const expressive = StyleVariant.material3Expressive;
  return ThemeData(
    colorScheme: scheme,
    typography: Typography.material2025(colorScheme: scheme),
    scaffoldBackgroundColor: page,
    filledButtonTheme: const FilledButtonThemeData(variant: expressive),
    outlinedButtonTheme: const OutlinedButtonThemeData(variant: expressive),
    textButtonTheme: const TextButtonThemeData(variant: expressive),
    iconButtonTheme: const IconButtonThemeData(variant: expressive),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: page,
      height: 68,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.all(20),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    extensions: [
      Marks(
        done: green.primary,
        onDone: green.onPrimary,
        doneSoft: green.primaryContainer,
        onDoneSoft: green.onPrimaryContainer,
        perfect: _gold,
        onPerfect: const Color(0xFF3D2E00),
        today: dark ? _gold : const Color(0xFFE3A300),
        card: card,
      ),
    ],
  );
}

VisualStyle visualsOf(BuildContext context) {
  final theme = Theme.of(context);
  final marks = Marks.of(context);
  final scheme = theme.colorScheme;
  return VisualStyle(
    done: marks.done,
    onDone: marks.onDone,
    track: scheme.surfaceContainerHighest,
    today: marks.today,
    ink: scheme.onSurface,
    quiet: scheme.onSurfaceVariant,
    label: theme.textTheme.labelMedium!,
  );
}

ThemeMode themeModeOf(Look look) => switch (look) {
  Look.system => ThemeMode.system,
  Look.light => ThemeMode.light,
  Look.dark => ThemeMode.dark,
};
