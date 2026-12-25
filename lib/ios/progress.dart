import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../data/stats.dart';
import '../data/store.dart';
import '../shared/habit_icons.dart';
import '../shared/visuals.dart';
import 'theme.dart';
import 'widgets.dart';

class ProgressTab extends StatelessWidget {
  const ProgressTab({super.key, required this.controller, required this.year});
  final GlassLargeTitleController controller;
  final int year;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final visuals = visualsOf(context);
    final s = store.data.yearStats(year, store.today);

    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(flex: 3, child: Text(label, style: Type.body.ink(context))),
          const SizedBox(width: 12),
          Flexible(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Type.headline.ink(context),
            ),
          ),
        ],
      ),
    );

    return TabContent(
      controller: controller,
      title: 'Progress',
      subtitle: '$year',
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                percent(s.average),
                style: Type.title1
                    .ink(context)
                    .copyWith(fontSize: 56, height: 1.1, letterSpacing: -1.5),
              ),
              const SizedBox(height: 2),
              Text(
                s.logged == 0
                    ? 'Log a day and your average shows up here.'
                    : 'average completion over '
                          '${plural(s.logged, 'logged day')}',
                style: Type.subhead.quiet(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Rows(
          children: [
            fact('Perfect days', '${s.perfect}'),
            fact('Best perfect streak', plural(s.bestStreak, 'day')),
            fact('Reviews done', '${s.reviewsDone} / ${s.reviewsTotal}'),
            fact('Money saved', money(store.data.currency, s.saved)),
          ],
        ),
        const SectionTitle('Month by month'),
        Panel(
          child: MonthBars(
            stats: s,
            today: store.today,
            style: visuals,
            readout: Type.headline.ink(context),
          ),
        ),
        const SectionTitle('My habits'),
        Rows(
          children: [
            for (final h in s.habits)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          iconOf(h.habit.icon),
                          size: 20,
                          color: color(context, accent),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            h.habit.name,
                            style: Type.body.ink(context),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          percent(h.rate),
                          style: Type.headline.ink(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    RateBar(value: h.rate, style: visuals),
                    const SizedBox(height: 6),
                    Text(
                      '${plural(h.done, 'day')} done',
                      style: Type.footnote.quiet(context),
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
