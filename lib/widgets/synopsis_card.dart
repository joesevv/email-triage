import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/triage_report.dart';
import '../theme.dart';

/// The plain-English summary of the last 24 hours. This card carries the one
/// shadow the app is allowed.
class SynopsisCard extends StatelessWidget {
  final TriageReport report;

  const SynopsisCard({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String counted = report.totalEmails == 1
        ? '1 email analyzed'
        : '${report.totalEmails} emails analyzed';

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: MetaColors.background,
        borderRadius: MetaShape.borderRadius,
        boxShadow: MetaShape.cardShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Synopsis', style: text.titleLarge),
          const SizedBox(height: 8),
          Text(report.synopsis, style: text.bodyLarge),
          const SizedBox(height: 12),
          Text(
            'Generated ${DateFormat('h:mm a').format(report.generatedAt)} '
            '· $counted',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}
