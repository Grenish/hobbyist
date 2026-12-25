import 'package:material_ui/material_ui.dart';

import '../data/stats.dart';
import '../shared/visuals.dart';
import 'theme.dart';

/// The day's score on a shape that gains petals as habits get done, and turns
/// gold on a perfect day.
class ScoreShape extends StatelessWidget {
  const ScoreShape({super.key, required this.score, this.size = 132});
  final DayScore score;
  final double size;

  static final _steps = [
    MaterialShapes.circle,
    MaterialShapes.cookie4Sided,
    MaterialShapes.cookie6Sided,
    MaterialShapes.cookie7Sided,
    MaterialShapes.cookie9Sided,
    MaterialShapes.sunny,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final marks = Marks.of(context);
    final step = score.perfect
        ? _steps.length - 1
        : (score.ratio * (_steps.length - 1)).floor();
    final (fill, ink) = score.perfect
        ? (marks.perfect, marks.onPerfect)
        : score.done > 0
        ? (marks.doneSoft, marks.onDoneSoft)
        : (
            theme.colorScheme.surfaceContainerHighest,
            theme.colorScheme.onSurface,
          );
    final time = motion(context, 700);
    return Semantics(
      label: '${score.done} of ${score.total} habits done',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedRotation(
              turns: step / 8,
              duration: time,
              curve: Curves.easeOutBack,
              child: AnimatedContainer(
                duration: time,
                curve: Curves.easeOutCubic,
                decoration: ShapeDecoration(
                  color: fill,
                  shape: MaterialShapeBorder(shape: _steps[step]),
                ),
              ),
            ),
            Center(
              child: MediaQuery.withNoTextScaling(
                child: Text.rich(
                  TextSpan(
                    text: '${score.done}',
                    children: [
                      TextSpan(
                        text: '/${score.total}',
                        style: TextStyle(fontSize: size * 0.17),
                      ),
                    ],
                  ),
                  style: theme.textTheme.displayMediumEmphasized!.copyWith(
                    color: ink,
                    fontSize: size * 0.34,
                    height: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
