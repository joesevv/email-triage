import '../models/email_message.dart';
import '../models/triage_report.dart';
import '../triage/rule_based_triage_engine.dart';
import 'auth_service.dart';
import 'demo_email_source.dart';
import 'email_source.dart';
import 'gmail_auth_service.dart';
import 'triage_analyzer.dart';

/// Central wiring point. Every implementation swap happens here and nowhere
/// else, so the screens never name a concrete service.
class Services {
  static AuthService auth = GmailAuthService();
  static EmailSource demoSource = DemoEmailSource();

  /// Set by [GmailAuthService] after a successful Gmail sign-in, and cleared
  /// again on sign-out. Null means "no live Gmail session".
  static EmailSource? gmailSource;
  static TriageAnalyzer analyzer = const RuleBasedTriageEngine();
}

/// The Stub* types below stand in for the real services in widget tests, which
/// point [Services] at them to keep the UI off the network and off the clock.
class StubAuthService implements AuthService {
  @override
  Future<AuthState> currentState() async => AuthState.signedOut;
  @override
  Future<AuthState> signIn() async => throw AuthUnavailable(
    'Gmail connect is not wired up in this build yet. Try the sample inbox.',
  );
  @override
  Future<void> signOut() async {}
}

class StubEmailSource implements EmailSource {
  @override
  Future<List<EmailMessage>> fetchLast24h() async {
    final now = DateTime.now();
    return [
      EmailMessage(
        id: 'stub-1',
        fromName: 'Stub Sender',
        fromEmail: 'stub1@example.com',
        subject: 'Stub one',
        snippet: 'First stub email.',
        body: 'First stub email.',
        receivedAt: now.subtract(const Duration(hours: 1)),
      ),
      EmailMessage(
        id: 'stub-2',
        fromName: 'Stub Sender',
        fromEmail: 'stub2@example.com',
        subject: 'Stub two',
        snippet: 'Second stub email.',
        body: 'Second stub email.',
        receivedAt: now.subtract(const Duration(hours: 2)),
      ),
      EmailMessage(
        id: 'stub-3',
        fromName: 'Stub Sender',
        fromEmail: 'stub3@example.com',
        subject: 'Stub three',
        snippet: 'Third stub email.',
        body: 'Third stub email.',
        receivedAt: now.subtract(const Duration(hours: 3)),
      ),
    ];
  }
}

class StubTriageAnalyzer implements TriageAnalyzer {
  @override
  Future<TriageReport> analyze(List<EmailMessage> emails, {DateTime? now}) async {
    final ts = now ?? DateTime.now();
    return TriageReport(
      generatedAt: ts,
      totalEmails: emails.length,
      synopsis:
          'Stub analyzer: ${emails.length} emails received in the last 24 hours.',
      deadlines: const [],
      importantPeople: const [],
      lifeUpdates: const [],
      likelySpam: const [],
      other: [
        for (final e in emails)
          TriagedEmail(
            email: e,
            category: TriageCategory.other,
            confidence: 0.5,
            reason: 'Stub classification',
          ),
      ],
    );
  }
}
