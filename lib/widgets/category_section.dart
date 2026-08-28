import 'package:flutter/material.dart';

import '../models/triage_report.dart';
import '../theme.dart';
import 'email_card.dart';

/// One triage bucket: a heavy category-coloured header with a count badge and
/// a stack of [EmailCard]s. Collapsible sections toggle on a header tap; the
/// header stays flat (no Material divider/splash noise).
class CategorySection extends StatefulWidget {
  final String title;
  final List<TriagedEmail> items;
  final CategoryColors categoryColors;
  final bool collapsible;
  final bool initiallyExpanded;

  const CategorySection({
    super.key,
    required this.title,
    required this.items,
    required this.categoryColors,
    this.collapsible = false,
    this.initiallyExpanded = true,
  });

  @override
  State<CategorySection> createState() => _CategorySectionState();
}

class _CategorySectionState extends State<CategorySection> {
  late bool _expanded = widget.initiallyExpanded;

  void _toggle() {
    if (!widget.collapsible) {
      return;
    }
    setState(() => _expanded = !_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    final Widget header = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Flexible(
            child: Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleLarge?.copyWith(color: widget.categoryColors.fg),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: widget.categoryColors.bg,
              borderRadius: MetaShape.borderRadius,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: Text(
              '${widget.items.length}',
              style: text.bodySmall?.copyWith(
                color: widget.categoryColors.fg,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          if (widget.collapsible) ...<Widget>[
            const Spacer(),
            Icon(
              _expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: 22,
              color: widget.categoryColors.fg,
            ),
          ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.collapsible)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggle,
            child: header,
          )
        else
          header,
        if (_expanded)
          for (final TriagedEmail item in widget.items)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: EmailCard(triagedEmail: item),
            ),
      ],
    );
  }
}
