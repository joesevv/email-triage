import 'package:intl/intl.dart';

import '../models/triage_report.dart';

/// Turns the triaged buckets into the two-to-four sentence plain-English
/// summary that sits at the top of the report.
///
/// Only non-empty buckets contribute a sentence, so the summary never says
/// "0 deadlines".
class SynopsisBuilder {
  const SynopsisBuilder();

  static final DateFormat _dayFormat = DateFormat('EEE, MMM d');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  /// "Fri, Aug 28 at 11:59 PM"
  static String formatDueDate(DateTime when) =>
      '${_dayFormat.format(when)} at ${_timeFormat.format(when)}';

  String build({
    required int totalEmails,
    required List<TriagedEmail> deadlines,
    required List<TriagedEmail> importantPeople,
    required List<TriagedEmail> lifeUpdates,
    required List<TriagedEmail> likelySpam,
    required List<TriagedEmail> other,
    required DateTime now,
  }) {
    if (totalEmails == 0) return 'No new emails in the last 24 hours.';

    final sentences = <String>[
      totalEmails == 1
          ? 'You received 1 email in the last 24 hours.'
          : 'You received $totalEmails emails in the last 24 hours.',
    ];

    if (deadlines.isNotEmpty) {
      sentences.add(_deadlineSentence(deadlines, now));
    }
    if (importantPeople.isNotEmpty) {
      sentences.add(
        importantPeople.length == 1
            ? '1 message from your professors or work needs attention.'
            : '${importantPeople.length} messages from your professors or work '
                  'need attention.',
      );
    }
    if (lifeUpdates.isNotEmpty) {
      final headline = _subjectOf(lifeUpdates.first);
      sentences.add(
        lifeUpdates.length == 1
            ? '1 life update: $headline.'
            : '${lifeUpdates.length} life updates, including $headline.',
      );
    }
    if (likelySpam.isNotEmpty) {
      sentences.add(
        likelySpam.length == 1
            ? '1 message looks like spam and was filtered to the bottom.'
            : '${likelySpam.length} messages look like spam and were filtered '
                  'to the bottom.',
      );
    }

    // Nothing but the catch-all bucket: say so rather than stopping at one
    // lonely sentence.
    if (sentences.length == 1 && other.isNotEmpty) {
      sentences.add(
        other.length == 1
            ? 'Nothing urgent — the one message left looks routine.'
            : 'Nothing urgent — all ${other.length} look routine.',
      );
    }

    return sentences.join(' ');
  }

  String _deadlineSentence(List<TriagedEmail> deadlines, DateTime now) {
    final nearest = deadlines.first;
    final due = nearest.deadline;
    final subject = _subjectOf(nearest);
    final overdue = due != null && due.isBefore(now);
    final dueClause = due == null
        ? ''
        : ' ${overdue ? 'was due' : 'due'} ${formatDueDate(due)}';
    if (deadlines.length == 1) {
      return overdue
          ? "1 has a deadline — '$subject'$dueClause."
          : "1 has an upcoming deadline — '$subject'$dueClause.";
    }
    final noun = overdue ? 'deadlines' : 'upcoming deadlines';
    return "${deadlines.length} have $noun — "
        "the nearest is '$subject'$dueClause.";
  }

  String _subjectOf(TriagedEmail triaged) {
    final subject = triaged.email.subject.trim();
    if (subject.isEmpty) return '(no subject)';
    // Avoid doubling punctuation when the sentence appends its own period.
    return subject.endsWith('.')
        ? subject.substring(0, subject.length - 1)
        : subject;
  }
}
