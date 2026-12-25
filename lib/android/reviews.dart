import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/stats.dart';
import '../data/store.dart';
import '../shared/visuals.dart';
import 'theme.dart';
import 'widgets.dart';

class ReviewsTab extends StatelessWidget {
  const ReviewsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final data = store.data;
    final theme = Theme.of(context);
    final now = store.today.sunday;
    final current = data.reviewFor(now);
    final s = data.yearStats(now.year, store.today);
    final past = [
      for (var y = now.year; y >= data.firstYear; y--)
        ...data.reviewWeeks(y, store.today),
    ].where((d) => d != now).toList();

    return TabPage(
      title: 'Reviews',
      subtitle: '${s.reviewsDone} of ${s.reviewsTotal} done in ${now.year}',
      actions: const [],
      children: [
        Segment(
          color: current.done
              ? Marks.of(context).doneSoft
              : theme.colorScheme.tertiaryContainer,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('This week', style: theme.textTheme.headlineSmallEmphasized),
              const SizedBox(height: 4),
              Text(weekRange(now), style: theme.textTheme.bodyLarge),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  sizeVariant: ButtonSizeVariant.medium,
                ),
                onPressed: () => push(context, ReviewPage(sunday: now)),
                child: Text(
                  current.done
                      ? 'Read review'
                      : current.isEmpty
                      ? 'Start review'
                      : 'Continue review',
                ),
              ),
            ],
          ),
        ),
        if (past.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 24, 4, 0),
            child: Text(
              'Finished weeks will collect here. Ten minutes every Sunday is '
              'enough.',
              style: theme.textTheme.bodyLarge!.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else ...[
          const SectionTitle('Earlier weeks'),
          Segments(
            children: [
              for (final d in past)
                SegmentTile(
                  title: weekRange(d),
                  subtitle:
                      data.reviewFor(d).answers[ReviewField.win] ??
                      (data.reviewFor(d).done ? 'Done' : 'Not reviewed'),
                  trailing: data.reviewFor(d).done
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: Marks.of(context).done,
                          semanticLabel: 'Done',
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () => push(context, ReviewPage(sunday: d)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class ReviewPage extends StatelessWidget {
  const ReviewPage({super.key, required this.sunday});
  final DateTime sunday;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final review = store.data.reviewFor(sunday);
    final text = Theme.of(context).textTheme;

    Widget label(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(t, style: text.titleMediumEmphasized),
    );

    return DetailPage(
      title: weekRange(sunday),
      children: [
        for (final f in ReviewField.values) ...[
          label(f.label),
          TextHolder(
            initial: review.answers[f] ?? '',
            builder: (context, controller) => TextField(
              controller: controller,
              minLines: 2,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: f.hint),
              onChanged: (t) => store.setAnswer(sunday, f, t),
            ),
          ),
        ],
        label('Money saved this week'),
        TextHolder(
          initial: review.saved == 0 ? '' : '${review.saved}',
          builder: (context, controller) => TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(9),
            ],
            decoration: InputDecoration(
              hintText: '0',
              prefixText: '${store.data.currency} ',
            ),
            onChanged: (t) => store.setSaved(sunday, t),
          ),
        ),
        const SizedBox(height: 28),
        if (review.done)
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              sizeVariant: ButtonSizeVariant.medium,
            ),
            onPressed: () =>
                store.setReview(sunday, review.copyWith(done: false)),
            child: const Text('Reopen review'),
          )
        else
          FilledButton(
            style: FilledButton.styleFrom(
              sizeVariant: ButtonSizeVariant.medium,
            ),
            onPressed: () {
              store.setReview(sunday, review.copyWith(done: true));
              Navigator.pop(context);
            },
            child: const Text('Mark as done'),
          ),
        const SizedBox(height: 12),
        Text(
          'Saved as you type.',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
      ],
    );
  }
}
