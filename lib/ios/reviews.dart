import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/stats.dart';
import '../data/store.dart';
import '../shared/visuals.dart';
import 'theme.dart';
import 'widgets.dart';

class ReviewsTab extends StatelessWidget {
  const ReviewsTab({super.key, required this.controller});
  final GlassLargeTitleController controller;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final data = store.data;
    final now = store.today.sunday;
    final current = data.reviewFor(now);
    final s = data.yearStats(now.year, store.today);
    final past = [
      for (var y = now.year; y >= data.firstYear; y--)
        ...data.reviewWeeks(y, store.today),
    ].where((d) => d != now).toList();

    return TabContent(
      controller: controller,
      title: 'Reviews',
      subtitle: '${s.reviewsDone} of ${s.reviewsTotal} done in ${now.year}',
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('This week', style: Type.title2.ink(context)),
                  ),
                  if (current.done) const _DoneMark(),
                ],
              ),
              const SizedBox(height: 2),
              Text(weekRange(now), style: Type.subhead.quiet(context)),
              const SizedBox(height: 16),
              MainButton(
                label: current.done
                    ? 'Read review'
                    : current.isEmpty
                    ? 'Start review'
                    : 'Continue review',
                prominent: !current.done,
                onTap: () => push(context, ReviewPage(sunday: now)),
              ),
            ],
          ),
        ),
        if (past.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 0),
            child: Text(
              'Finished weeks will collect here. Ten minutes every Sunday is '
              'enough.',
              style: Type.subhead.quiet(context),
            ),
          )
        else ...[
          const SectionTitle('Earlier weeks'),
          Rows(
            children: [
              for (final d in past)
                RowItem(
                  title: weekRange(d),
                  subtitle:
                      data.reviewFor(d).answers[ReviewField.win] ??
                      (data.reviewFor(d).done ? 'Done' : 'Not reviewed'),
                  trailing: data.reviewFor(d).done ? const _DoneMark() : null,
                  onTap: () => push(context, ReviewPage(sunday: d)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _DoneMark extends StatelessWidget {
  const _DoneMark();

  @override
  Widget build(BuildContext context) => Icon(
    CupertinoIcons.checkmark_circle_fill,
    color: color(context, doneColor),
    semanticLabel: 'Done',
  );
}

class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key, required this.sunday});
  final DateTime sunday;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final review = store.data.reviewFor(sunday);

    Widget label(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(t, style: Type.headline.ink(context)),
    );

    return DetailPage(
      title: weekRange(sunday),
      children: [
        for (final f in ReviewField.values) ...[
          label(f.label),
          TextHolder(
            initial: review.answers[f] ?? '',
            builder: (context, controller) => PanelField(
              controller: controller,
              hint: f.hint,
              minLines: 2,
              onChanged: (t) => store.setAnswer(sunday, f, t),
            ),
          ),
        ],
        label('Money saved this week'),
        TextHolder(
          initial: review.saved == 0 ? '' : '${review.saved}',
          builder: (context, controller) => PanelField(
            controller: controller,
            hint: '0',
            maxLines: 1,
            numeric: true,
            prefix: store.data.currency,
            onChanged: (t) => store.setSaved(sunday, t),
          ),
        ),
        const SizedBox(height: 28),
        if (review.done)
          MainButton(
            label: 'Reopen review',
            prominent: false,
            onTap: () => store.setReview(sunday, review.copyWith(done: false)),
          )
        else
          MainButton(
            label: 'Mark as done',
            onTap: () {
              HapticFeedback.mediumImpact();
              store.setReview(sunday, review.copyWith(done: true));
              Navigator.of(context).pop();
            },
          ),
        const SizedBox(height: 12),
        Text(
          'Saved as you type.',
          textAlign: TextAlign.center,
          style: Type.footnote.quiet(context),
        ),
      ],
    );
  }
}
