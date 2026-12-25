import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../shared/visuals.dart';
import 'widgets.dart';

class RulesTab extends StatelessWidget {
  const RulesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final promises = store.data.commitments;
    return TabPage(
      title: 'Rules',
      subtitle: promises.isEmpty
          ? 'Tap a rule to write your own promise'
          : '${promises.length} of ${rules.length} promised',
      actions: const [],
      children: [
        Segments(
          children: [
            for (final r in rules)
              Segment(
                onTap: () => push(context, RulePage(rule: r)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 40,
                      child: Text(
                        '${r.number}',
                        style: theme.textTheme.titleLargeEmphasized!.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.title,
                            style: theme.textTheme.titleMediumEmphasized,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            promises[r.number] ?? r.action,
                            style: theme.textTheme.bodyMedium!.copyWith(
                              color: promises.containsKey(r.number)
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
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

class RulePage extends StatelessWidget {
  const RulePage({super.key, required this.rule});
  final Rule rule;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return DetailPage(
      title: 'Rule ${rule.number}',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
          child: Text(
            rule.title,
            style: theme.textTheme.headlineLargeEmphasized,
          ),
        ),
        Segments(
          children: [
            for (final (label, value) in [
              ('What to do', rule.action),
              ('How to measure it', rule.target),
            ])
              Segment(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: quiet),
                    const SizedBox(height: 4),
                    Text(value, style: theme.textTheme.bodyLarge),
                  ],
                ),
              ),
          ],
        ),
        const SectionTitle('My promise'),
        TextHolder(
          initial: store.data.commitments[rule.number] ?? '',
          builder: (context, controller) => TextField(
            controller: controller,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'I will…'),
            onChanged: (t) => store.setCommitment(rule.number, t),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Saved as you type.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
