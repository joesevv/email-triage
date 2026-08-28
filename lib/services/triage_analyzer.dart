import '../models/email_message.dart';
import '../models/triage_report.dart';

/// Classifies a batch of emails into a TriageReport.
/// `now` is injectable for deterministic tests; defaults to DateTime.now().
abstract class TriageAnalyzer {
  Future<TriageReport> analyze(List<EmailMessage> emails, {DateTime? now});
}
