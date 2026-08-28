import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/triage_report.dart';
import '../theme.dart';

/// A single triaged email: flat white tile, 1px hairline border, 5px radius.
class EmailCard extends StatelessWidget {
  final TriagedEmail triagedEmail;

  const EmailCard({super.key, required this.triagedEmail});

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final CategoryColors colors = categoryColorsFor(triagedEmail.category);
    final DateTime? deadline = triagedEmail.deadline;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: MetaColors.background,
        borderRadius: MetaShape.borderRadius,
        border: Border.fromBorderSide(MetaShape.hairline),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Expanded(
                child: Text(
                  triagedEmail.email.fromName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                DateFormat('h:mm a').format(triagedEmail.email.receivedAt),
                style: text.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            triagedEmail.email.subject,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            triagedEmail.email.snippet,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.bodyMedium?.copyWith(color: MetaColors.mutedText),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              _Badge(label: triagedEmail.reason, fg: colors.fg, bg: colors.bg),
              if (deadline != null) _DeadlineBadge(deadline: deadline),
            ],
          ),
        ],
      ),
    );
  }
}

/// A soft chip: category background, category foreground text, 5px radius.
class _Badge extends StatelessWidget {
  final String label;
  final Color fg;
  final Color bg;
  final FontWeight fontWeight;

  const _Badge({
    required this.label,
    required this.fg,
    required this.bg,
    this.fontWeight = FontWeight.w400,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: MetaShape.borderRadius,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: fg, fontWeight: fontWeight),
      ),
    );
  }
}

/// "Due Fri, Mar 6 · 5:00 PM · in 2d" — warning orange, deadline red past due.
class _DeadlineBadge extends StatelessWidget {
  final DateTime deadline;

  const _DeadlineBadge({required this.deadline});

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final bool pastDue = deadline.isBefore(now);
    final String due =
        'Due ${DateFormat('EEE, MMM d').format(deadline)} · '
        '${DateFormat('h:mm a').format(deadline)}';

    return _Badge(
      label: '$due · ${_urgencyLabel(deadline, now)}',
      fg: pastDue ? MetaColors.error : MetaColors.warning,
      bg: pastDue ? MetaColors.redBg : MetaColors.orangeBg,
      fontWeight: FontWeight.w700,
    );
  }
}

/// Relative urgency: "in 2d", "in 5h", "in 20m", "past due".
String _urgencyLabel(DateTime deadline, DateTime now) {
  final Duration left = deadline.difference(now);
  if (left.isNegative) {
    return 'past due';
  }
  if (left.inDays >= 1) {
    return 'in ${left.inDays}d';
  }
  if (left.inHours >= 1) {
    return 'in ${left.inHours}h';
  }
  if (left.inMinutes >= 1) {
    return 'in ${left.inMinutes}m';
  }
  return 'due now';
}
