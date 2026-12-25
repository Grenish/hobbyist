import 'package:material_ui/material_ui.dart';

import '../data/stats.dart';
import '../data/store.dart';
import '../shared/visuals.dart';
import '../shared/habit_icons.dart';
import 'theme.dart';
import 'widgets.dart';

class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key});

  @override
  State<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<ProgressTab> {
  int? _year;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final visuals = visualsOf(context);
    final year = _year ?? store.today.year;
    final s = store.data.yearStats(year, store.today);
    final first = store.data.firstYear;

    return TabPage(
      title: 'Progress',
      subtitle: '$year',
      actions: [
        if (first < store.today.year) ...[
          IconButton(
            tooltip: 'Previous year',
            onPressed: year > first
                ? () => setState(() => _year = year - 1)
                : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          IconButton(
            tooltip: 'Next year',
            onPressed: year < store.today.year
                ? () => setState(() => _year = year + 1)
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ],
      children: [
        Segments(
          children: [
            Segment(
              color: scheme.primaryContainer,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    percent(s.average),
                    style: theme.textTheme.displayLargeEmphasized!.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  Text(
                    s.logged == 0
                        ? 'Log a day and your average shows up here.'
                        : 'average completion over '
                              '${plural(s.logged, 'logged day')}',
                    style: theme.textTheme.bodyLarge!.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            _Fact('Perfect days', '${s.perfect}'),
            _Fact('Best perfect streak', plural(s.bestStreak, 'day')),
            _Fact('Reviews done', '${s.reviewsDone} / ${s.reviewsTotal}'),
            _Fact('Money saved', money(store.data.currency, s.saved)),
          ],
        ),
        const SectionTitle('Month by month'),
        Segment(
          child: MonthBars(
            stats: s,
            today: store.today,
            style: visuals,
            readout: theme.textTheme.titleMediumEmphasized!,
          ),
        ),
        const SectionTitle('My habits'),
        Segments(
          children: [
            for (final h in s.habits)
              Segment(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          iconOf(h.habit.icon),
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            h.habit.name,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          percent(h.rate),
                          style: theme.textTheme.titleMediumEmphasized,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    RateBar(value: h.rate, style: visuals),
                    const SizedBox(height: 8),
                    Text(
                      '${plural(h.done, 'day')} done',
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Segment(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(flex: 3, child: Text(label, style: text.bodyLarge)),
          const SizedBox(width: 12),
          Flexible(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: text.titleLargeEmphasized,
            ),
          ),
        ],
      ),
    );
  }
}
