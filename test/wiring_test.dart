import 'package:email_triage_app/models/triage_report.dart';
import 'package:email_triage_app/services/demo_email_source.dart';
import 'package:email_triage_app/services/gmail_auth_service.dart';
import 'package:email_triage_app/services/locator.dart';
import 'package:email_triage_app/triage/rule_based_triage_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Thursday, 27 August 2026 at 12:00 local — the same instant the engine
/// tests pin, so the demo inbox resolves identically here.
final DateTime kNow = DateTime(2026, 8, 27, 12);

void main() {
  group('locator defaults', () {
    test('ship the real implementations, not the stubs', () {
      expect(Services.auth, isA<GmailAuthService>());
      expect(Services.demoSource, isA<DemoEmailSource>());
      expect(Services.analyzer, isA<RuleBasedTriageEngine>());
    });

    test('gmailSource stays null until a successful sign-in', () {
      expect(Services.gmailSource, isNull);
    });
  });

  group('demo pipeline through the locator', () {
    late TriageReport report;

    setUpAll(() async {
      final emails = await DemoEmailSource(
        clock: () => kNow,
      ).fetchLast24h();
      report = await Services.analyzer.analyze(emails, now: kNow);
    });

    test('every demo email is accounted for', () {
      expect(report.totalEmails, 15);
      final int filed =
          report.deadlines.length +
          report.importantPeople.length +
          report.lifeUpdates.length +
          report.likelySpam.length +
          report.other.length;
      expect(filed, 15);
    });

    test('the four headline buckets all have something in them', () {
      expect(report.deadlines, isNotEmpty);
      expect(report.importantPeople, isNotEmpty);
      expect(report.lifeUpdates, isNotEmpty);
      expect(report.likelySpam, isNotEmpty);
    });

    test('the synopsis is written and counts the inbox', () {
      expect(report.synopsis, isNotEmpty);
      expect(report.synopsis, contains('15'));
    });

    test('deadlines are sorted soonest-first and all carry a date', () {
      for (final TriagedEmail item in report.deadlines) {
        expect(
          item.deadline,
          isNotNull,
          reason: '${item.email.id} is in deadlines with no due date',
        );
      }
      for (int i = 1; i < report.deadlines.length; i++) {
        expect(
          report.deadlines[i - 1].deadline!.isAfter(
            report.deadlines[i].deadline!,
          ),
          isFalse,
          reason: 'deadline ${i - 1} should not be later than deadline $i',
        );
      }
    });
  });
}
