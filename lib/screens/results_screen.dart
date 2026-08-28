import 'package:flutter/material.dart';

import '../models/triage_report.dart';
import '../theme.dart';
import '../widgets/category_section.dart';
import '../widgets/synopsis_card.dart';

/// The triage output: synopsis on top, then the buckets in priority order.
class ResultsScreen extends StatelessWidget {
  final TriageReport report;

  const ResultsScreen({super.key, required this.report});

  bool get _isEmpty =>
      report.deadlines.isEmpty &&
      report.importantPeople.isEmpty &&
      report.lifeUpdates.isEmpty &&
      report.likelySpam.isEmpty &&
      report.other.isEmpty;

  @override
  Widget build(BuildContext context) {
    final List<Widget> sections = <Widget>[
      if (report.deadlines.isNotEmpty)
        CategorySection(
          title: 'Deadlines',
          items: report.deadlines,
          categoryColors: categoryColorsFor(TriageCategory.deadline),
        ),
      if (report.importantPeople.isNotEmpty)
        CategorySection(
          title: 'Teachers & Work',
          items: report.importantPeople,
          categoryColors: categoryColorsFor(TriageCategory.importantPerson),
        ),
      if (report.lifeUpdates.isNotEmpty)
        CategorySection(
          title: 'Life Updates',
          items: report.lifeUpdates,
          categoryColors: categoryColorsFor(TriageCategory.lifeUpdate),
        ),
      if (report.likelySpam.isNotEmpty)
        CategorySection(
          title: 'Likely Spam',
          items: report.likelySpam,
          categoryColors: categoryColorsFor(TriageCategory.likelySpam),
          collapsible: true,
          initiallyExpanded: false,
        ),
      if (report.other.isNotEmpty)
        CategorySection(
          title: 'Everything Else',
          items: report.other,
          categoryColors: categoryColorsFor(TriageCategory.other),
          collapsible: true,
          initiallyExpanded: false,
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Triage Results'),
        actions: <Widget>[
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Run again',
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: <Widget>[
            SynopsisCard(report: report),
            const SizedBox(height: 24),
            if (_isEmpty)
              const _EmptyState()
            else
              for (final Widget section in sections) ...<Widget>[
                section,
                const SizedBox(height: 24),
              ],
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.inbox_outlined,
            size: 44,
            color: MetaColors.mutedText,
          ),
          const SizedBox(height: 14),
          Text(
            'Nothing to triage',
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Your last 24 hours came back clean. Enjoy the quiet inbox.',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: MetaColors.mutedText),
          ),
        ],
      ),
    );
  }
}
