import 'email_message.dart';

enum TriageCategory { deadline, importantPerson, lifeUpdate, likelySpam, other }

class TriagedEmail {
  final EmailMessage email;
  final TriageCategory category;
  final double confidence; // 0.0–1.0
  final String reason; // short human-readable "why it was filed here"
  final DateTime? deadline; // extracted due date when category == deadline

  const TriagedEmail({
    required this.email,
    required this.category,
    required this.confidence,
    required this.reason,
    this.deadline,
  });
}

class TriageReport {
  final DateTime generatedAt;
  final int totalEmails;
  final String synopsis; // 2–4 plain-English sentences summarizing the day
  final List<TriagedEmail> deadlines; // sorted soonest-first
  final List<TriagedEmail> importantPeople;
  final List<TriagedEmail> lifeUpdates;
  final List<TriagedEmail> likelySpam;
  final List<TriagedEmail> other;

  const TriageReport({
    required this.generatedAt,
    required this.totalEmails,
    required this.synopsis,
    required this.deadlines,
    required this.importantPeople,
    required this.lifeUpdates,
    required this.likelySpam,
    required this.other,
  });
}
