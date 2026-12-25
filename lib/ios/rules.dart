import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../shared/visuals.dart';
import 'theme.dart';
import 'widgets.dart';

class RulesTab extends StatelessWidget {
  const RulesTab({super.key, required this.controller});
  final GlassLargeTitleController controller;

  @override
  Widget build(BuildContext context) {
    final promises = StoreScope.of(context).data.commitments;
    return TabContent(
      controller: controller,
      title: 'Rules',
      subtitle: promises.isEmpty
          ? 'Tap a rule to write your own promise'
          : '${promises.length} of ${rules.length} promised',
      children: [
        Rows(
          indent: 54,
          children: [
            for (final r in rules)
              RowItem(
                leading: SizedBox(
                  width: 24,
                  child: Text(
                    '${r.number}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: Type.headline.copyWith(
                      color: color(context, accent),
                    ),
                  ),
                ),
                title: r.title,
                subtitle: promises[r.number] ?? r.action,
                onTap: () => push(context, RulePage(rule: r)),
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
    return DetailPage(
      title: 'Rule ${rule.number}',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Text(rule.title, style: Type.title1.ink(context)),
        ),
        Rows(
          children: [
            for (final (label, value) in [
              ('What to do', rule.action),
              ('How to measure it', rule.target),
            ])
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Type.footnote.quiet(context)),
                    const SizedBox(height: 2),
                    Text(value, style: Type.body.ink(context)),
                  ],
                ),
              ),
          ],
        ),
        const SectionTitle('My promise'),
        TextHolder(
          initial: store.data.commitments[rule.number] ?? '',
          builder: (context, controller) => PanelField(
            controller: controller,
            hint: 'I will…',
            minLines: 3,
            onChanged: (t) => store.setCommitment(rule.number, t),
          ),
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
