import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'theme.dart';

/// A soft wash of colour behind the top of every page, for the glass to bend.
class PageBackground extends StatelessWidget {
  const PageBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final page = color(context, pageColor);
    // Two colours, end to end: extra stops leave visible seams on some GPUs.
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(
              color(context, accent).withValues(alpha: 0.26),
              page,
            ),
            page,
          ],
        ),
      ),
      child: const SizedBox.expand(),
    );
  }
}

const _navBarHeight = 44.0;

/// Lines the bar buttons up with the edges of the cards below them.
const barPadding = EdgeInsets.symmetric(horizontal: 16);

/// Space the floating tab bar takes up above the home indicator.
const _tabBarHeight = 62.0 + 20.0;

/// One tab's scrolling content. The bars belong to the scaffold around it.
class TabContent extends StatelessWidget {
  const TabContent({
    super.key,
    required this.controller,
    required this.title,
    this.subtitle,
    required this.children,
  });
  final GlassLargeTitleController controller;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return CustomScrollView(
      controller: controller.scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverPadding(padding: EdgeInsets.only(top: safe.top + _navBarHeight)),
        GlassLargeTitle(
          // It measures itself once, to know when the small title takes over.
          // An app's first frame can have no width at all, so measure again
          // whenever the width or the text size changes.
          key: ValueKey((
            MediaQuery.sizeOf(context).width,
            MediaQuery.textScalerOf(context).scale(34),
          )),
          text: title,
          controller: controller,
          padding: EdgeInsetsDirectional.fromSTEB(
            20,
            10,
            20,
            subtitle == null ? 12 : 0,
          ),
        ),
        if (subtitle != null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            sliver: SliverToBoxAdapter(
              child: Text(subtitle!, style: Type.subhead.quiet(context)),
            ),
          ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            safe.bottom + _tabBarHeight + 24,
          ),
          sliver: SliverList.list(children: children),
        ),
      ],
    );
  }
}

/// A pushed page with a glass back button.
class DetailPage extends StatelessWidget {
  const DetailPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return GlassScaffold(
      background: const PageBackground(),
      appBar: GlassAppBar(
        padding: barPadding,
        title: Text(title),
        leading: GlassIconButton(
          icon: const Icon(CupertinoIcons.chevron_back),
          semanticLabel: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          safe.top + _navBarHeight + 16,
          16,
          safe.bottom + 32,
        ),
        children: children,
      ),
    );
  }
}

/// A solid card. Glass is kept for bars, buttons and sheets.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.tint,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? tint;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: color(context, tint ?? cardColor),
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.all(Radius.circular(26)),
      ),
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// An inset grouped list: rows on one card with hairlines between them.
class Rows extends StatelessWidget {
  const Rows({super.key, required this.children, this.indent = 16});
  final List<Widget> children;
  final double indent;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: ClipRSuperellipse(
      borderRadius: const BorderRadius.all(Radius.circular(26)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Padding(
                padding: EdgeInsetsDirectional.only(start: indent, end: 16),
                child: SizedBox(
                  height: 1 / MediaQuery.devicePixelRatioOf(context),
                  child: ColoredBox(
                    color: color(context, CupertinoColors.separator),
                  ),
                ),
              ),
            children[i],
          ],
        ],
      ),
    ),
  );
}

class RowItem extends StatefulWidget {
  const RowItem({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.titleColor,
    this.chevron = true,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;

  /// Show the disclosure arrow on rows that open a page.
  final bool chevron;

  @override
  State<RowItem> createState() => _RowItemState();
}

class _RowItemState extends State<RowItem> {
  bool _down = false;

  void _press(bool down) {
    if (widget.onTap != null) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: widget.onTap != null,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _press(true),
      onTapUp: (_) => _press(false),
      onTapCancel: () => _press(false),
      child: ColoredBox(
        color: _down
            ? color(context, CupertinoColors.systemGrey4)
            : const Color(0x00000000),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                if (widget.leading != null) ...[
                  widget.leading!,
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: Type.body
                            .ink(context)
                            .copyWith(
                              color: widget.titleColor == null
                                  ? null
                                  : color(context, widget.titleColor!),
                            ),
                      ),
                      if (widget.subtitle != null)
                        Text(
                          widget.subtitle!,
                          style: Type.subhead.quiet(context),
                        ),
                    ],
                  ),
                ),
                if (widget.trailing != null) ...[
                  const SizedBox(width: 12),
                  widget.trailing!,
                ] else if (widget.onTap != null && widget.chevron) ...[
                  const SizedBox(width: 12),
                  Icon(
                    CupertinoIcons.chevron_forward,
                    size: 16,
                    color: color(context, CupertinoColors.tertiaryLabel),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 28, 4, 10),
    child: Semantics(
      header: true,
      child: Text(text, style: Type.title2.ink(context)),
    ),
  );
}

/// A text field on its own card, in the page's body text.
class PanelField extends StatelessWidget {
  const PanelField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.minLines = 1,
    this.maxLines = 8,
    this.prefix,
    this.numeric = false,
    this.autofocus = false,
    this.maxLength,
  });
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final int minLines;
  final int maxLines;
  final String? prefix;
  final bool numeric;
  final bool autofocus;
  final int? maxLength;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: CupertinoTextField.borderless(
      controller: controller,
      onChanged: onChanged,
      minLines: minLines,
      maxLines: maxLines,
      maxLength: maxLength,
      autofocus: autofocus,
      padding: EdgeInsets.fromLTRB(prefix == null ? 16 : 6, 15, 16, 15),
      placeholder: hint,
      placeholderStyle: Type.body.copyWith(
        color: CupertinoColors.placeholderText.resolveFrom(context),
      ),
      style: Type.body.ink(context),
      prefix: prefix == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Text(prefix!, style: Type.body.quiet(context)),
            ),
      keyboardType: numeric
          ? TextInputType.number
          : maxLines == 1
          ? TextInputType.text
          : TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      // The number pad has no Done key.
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
    ),
  );
}

/// The one main action on a page.
class MainButton extends StatelessWidget {
  const MainButton({
    super.key,
    required this.label,
    required this.onTap,
    this.prominent = true,
    this.tint,
  });
  final String label;
  final VoidCallback? onTap;
  final bool prominent;

  /// Replaces the accent colour. White has to be readable on it.
  final Color? tint;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: GlassButton.custom(
      height: 54,
      width: double.infinity,
      useOwnLayer: true,
      shape: const LiquidRoundedSuperellipse(borderRadius: 27),
      style: prominent ? GlassButtonStyle.prominent : GlassButtonStyle.filled,
      // The same blue in dark mode, so the white label stays readable.
      tintColor: prominent ? tint ?? accent.color : null,
      enabled: onTap != null,
      label: label,
      onTap: onTap ?? () {},
      child: Text(label, style: Type.headline),
    ),
  );
}

/// A segmented control over a handful of values.
class ChoiceRow<T extends Object> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelect,
  });
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) => GlassSegmentedControl(
    height: 44,
    segments: [for (final v in values) GlassSegment(label: label(v))],
    selectedIndex: values.indexOf(selected),
    onSegmentSelected: (i) => onSelect(values[i]),
  );
}

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(CupertinoPageRoute(builder: (_) => page));

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  return await GlassDialog.show<bool>(
        context: context,
        title: title,
        // The package's own message grey is too faint on glass.
        content: Text(message, style: Type.subhead.quiet(context)),
        actions: [
          GlassDialogAction(
            label: 'Cancel',
            onPressed: () => navigator.pop(false),
          ),
          GlassDialogAction(
            label: action,
            isDestructive: true,
            onPressed: () => navigator.pop(true),
          ),
        ],
      ) ??
      false;
}
