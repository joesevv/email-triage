import 'package:email_triage_app/models/email_message.dart';
import 'package:email_triage_app/models/triage_report.dart';
import 'package:email_triage_app/services/demo_email_source.dart';
import 'package:email_triage_app/triage/rule_based_triage_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Thursday, 27 August 2026 at 12:00 local. Every test pins this instant, so
/// nothing here depends on the wall clock.
final DateTime kNow = DateTime(2026, 8, 27, 12);

const RuleBasedTriageEngine engine = RuleBasedTriageEngine();

EmailMessage email({
  String id = 'e1',
  String fromName = 'Sam Rivera',
  String fromEmail = 'sam.rivera@mailbox.example.com',
  String subject = 'Hello',
  String body = 'Hello there.',
  Duration ago = const Duration(hours: 2),
  List<String> labelIds = const ['INBOX'],
}) {
  return EmailMessage(
    id: id,
    fromName: fromName,
    fromEmail: fromEmail,
    subject: subject,
    snippet: body,
    body: body,
    receivedAt: kNow.subtract(ago),
    labelIds: labelIds,
  );
}

/// Runs the real pipeline on a single email and returns where it landed.
Future<TriagedEmail> triageOne(EmailMessage message) async {
  final report = await engine.analyze([message], now: kNow);
  final all = <TriagedEmail>[
    ...report.deadlines,
    ...report.importantPeople,
    ...report.lifeUpdates,
    ...report.likelySpam,
    ...report.other,
  ];
  expect(all.length, 1, reason: 'every email must land in exactly one bucket');
  return all.single;
}

class _Case {
  const _Case(this.name, this.message, this.expected);

  final String name;
  final EmailMessage message;
  final TriageCategory expected;
}

void main() {
  // ===========================================================================
  // Category table — every category reached through several signal types.
  // ===========================================================================
  final cases = <_Case>[
    // --- spam ---------------------------------------------------------------
    _Case(
      'Gmail SPAM label overrides everything, even a trusted .edu sender',
      email(
        fromName: 'Dr. Elena Vasquez',
        fromEmail: 'e.vasquez@statecollege.edu',
        subject: 'Homework 2 is due this Friday',
        body: 'Submit Homework 2 by this Friday at 11:59 PM.',
        labelIds: const ['SPAM'],
      ),
      TriageCategory.likelySpam,
    ),
    _Case(
      'crypto giveaway from a .xyz domain',
      email(
        fromName: 'CoinVault Rewards',
        fromEmail: 'rewards@coinvaultpro.xyz',
        subject: 'DOUBLE YOUR BITCOIN TODAY',
        body: 'Send BTC to our wallet address and get double back. Act now.',
      ),
      TriageCategory.likelySpam,
    ),
    _Case(
      'prize scam: ALL-CAPS subject plus lottery language',
      email(
        fromName: 'Prize Central',
        fromEmail: 'claims@prizecentral.example.com',
        subject: 'CONGRATULATIONS YOU ARE OUR WINNER',
        body: 'You have won a \$500 gift card. Claim your \$500 prize now.',
      ),
      TriageCategory.likelySpam,
    ),
    _Case(
      'marketing-blast mailbox plus promo phrasing',
      email(
        fromName: 'UrbanFit',
        fromEmail: 'marketing@urbanfit.example.com',
        subject: 'New drops just landed',
        body: 'Free shipping this week, plus an exclusive deal for members.',
      ),
      TriageCategory.likelySpam,
    ),

    // --- deadline -----------------------------------------------------------
    _Case(
      'explicit date plus a deadline keyword',
      email(
        fromName: 'Dr. Elena Vasquez',
        fromEmail: 'e.vasquez@statecollege.edu',
        subject: 'Project milestone',
        body: 'The milestone write-up is due September 3.',
      ),
      TriageCategory.deadline,
    ),
    _Case(
      'relative date plus a deadline keyword, untrusted sender',
      email(
        fromName: 'Club Secretary',
        fromEmail: 'club@studentorgs.example.com',
        subject: 'Officer elections',
        body: 'Please RSVP by Friday if you plan to run for a seat.',
      ),
      TriageCategory.deadline,
    ),
    _Case(
      'adversarial: promo-styled ALL-CAPS subject from a .edu sender '
      'about a real deadline',
      email(
        fromName: 'Academic Advising',
        fromEmail: 'advising@statecollege.edu',
        subject: 'LAST CHANCE TO REGISTER FOR SPRING — ACT NOW',
        body: 'You must register by September 3 to keep your seat.',
      ),
      TriageCategory.deadline,
    ),
    _Case(
      'past-due date still files as a deadline',
      email(
        fromName: 'Dr. Elena Vasquez',
        fromEmail: 'e.vasquez@statecollege.edu',
        subject: 'Assignment 3',
        body: 'Assignment 3 was due August 26 at 5:00 PM.',
        ago: const Duration(hours: 20),
      ),
      TriageCategory.deadline,
    ),
    _Case(
      'a date beyond the 30-day window is not a deadline',
      email(
        fromName: 'Conference Committee',
        fromEmail: 'papers@confhub.example.com',
        subject: 'Call for papers',
        body: 'Abstracts are due 12/15 this year.',
      ),
      TriageCategory.other,
    ),
    _Case(
      'a date with no deadline wording is not a deadline',
      email(
        fromName: 'Sam Rivera',
        fromEmail: 'sam.rivera@mailbox.example.com',
        subject: 'Road trip',
        body: 'We are driving up on September 3 if you want to come along.',
      ),
      TriageCategory.other,
    ),

    // --- important person ---------------------------------------------------
    _Case(
      'plain .edu sender',
      email(
        fromName: 'Registrar',
        fromEmail: 'registrar@statecollege.edu',
        subject: 'Your enrollment verification is attached',
        body: 'The verification letter you requested is attached.',
      ),
      TriageCategory.importantPerson,
    ),
    _Case(
      'professor title in the sender name',
      email(
        fromName: 'Prof. Alan Mireles',
        fromEmail: 'a.mireles@mailbox.example.com',
        subject: 'Feedback on your draft',
        body: 'I left comments in the margins. Nice work on the intro.',
      ),
      TriageCategory.importantPerson,
    ),
    _Case(
      'manager plus a meeting subject',
      email(
        fromName: 'Marcus Webb (Store Manager)',
        fromEmail: 'marcus.webb@brightsidecoffee.example.com',
        subject: 'Team meeting moved to 9 AM',
        body: 'Moving the team huddle so it stops colliding with your class.',
      ),
      TriageCategory.importantPerson,
    ),
    _Case(
      'LMS sender',
      email(
        fromName: 'Gradescope',
        fromEmail: 'no-reply@gradescope.example.com',
        subject: 'Your submission was regraded',
        body: 'A regrade request on Lab 2 was resolved by the grader.',
      ),
      TriageCategory.importantPerson,
    ),
    _Case(
      'subject evidence alone (grades) from a neutral sender',
      email(
        fromName: 'Student Records',
        fromEmail: 'records@campusdata.example.com',
        subject: 'Your midterm grade is posted',
        body: 'Log in to see the posted score for the midterm.',
      ),
      TriageCategory.importantPerson,
    ),

    // --- life update --------------------------------------------------------
    _Case(
      'weather advisory from a weather sender',
      email(
        fromName: 'National Weather Service Alerts',
        fromEmail: 'alerts@nws-weather.example.com',
        subject: 'Flash Flood Watch for your area',
        body: 'A Flash Flood Watch is in effect for your parish this evening.',
      ),
      TriageCategory.lifeUpdate,
    ),
    _Case(
      'closure notice',
      email(
        fromName: 'StateCollege Campus Alerts',
        fromEmail: 'alerts@campusready.example.com',
        subject: 'Middleton Hall closed today',
        body: 'The building is closed after a water main break.',
      ),
      TriageCategory.lifeUpdate,
    ),
    _Case(
      'bank fraud alert',
      email(
        fromName: 'North Harbor Bank Security',
        fromEmail: 'security@northharbor-bank.example.com',
        subject: 'Did you just sign in from a new device?',
        body: 'We flagged it as suspicious activity and paused transfers.',
      ),
      TriageCategory.lifeUpdate,
    ),
    _Case(
      'package out for delivery',
      email(
        fromName: 'ParcelPath Tracking',
        fromEmail: 'notifications@parcelpath.example.com',
        subject: 'Your package is out for delivery',
        body: 'Order PP-4471 is on the truck and should arrive this evening.',
      ),
      TriageCategory.lifeUpdate,
    ),
    _Case(
      'utility statement with a payment due date lands in deadlines, '
      'not life updates',
      email(
        fromName: 'Parish Power Cooperative',
        fromEmail: 'billing@parishpowercoop.example.com',
        subject: 'Your August statement is ready',
        body: 'The balance of \$84.19 is due September 8.',
      ),
      TriageCategory.deadline,
    ),

    // --- other --------------------------------------------------------------
    _Case(
      'legitimate newsletter',
      email(
        fromName: 'Byte-Size Weekly',
        fromEmail: 'hello@bytesizeweekly.example.com',
        subject: 'Byte-Size Weekly #142',
        body: 'This week: async primitives and three small packages.',
      ),
      TriageCategory.other,
    ),
    _Case(
      'service notification',
      email(
        fromName: 'GitForge',
        fromEmail: 'notifications@gitforge.example.com',
        subject: '[gitforge] 3 checks passed on main',
        body: 'All checks have passed on commit 8f21c04.',
      ),
      TriageCategory.other,
    ),
  ];

  group('classification', () {
    for (final c in cases) {
      test(c.name, () async {
        final triaged = await triageOne(c.message);
        expect(triaged.category, c.expected, reason: triaged.reason);
      });
    }
  });

  // ===========================================================================
  // Signal-specific expectations
  // ===========================================================================
  group('confidence, reasons and priors', () {
    test('Gmail SPAM label is 0.99 with a fixed reason', () async {
      final triaged = await triageOne(
        email(subject: 'Anything', labelIds: const ['SPAM']),
      );
      expect(triaged.confidence, 0.99);
      expect(triaged.reason, 'Gmail marked this spam');
    });

    test(
      'CATEGORY_PROMOTIONS is the prior that tips a mild promo over the line',
      () async {
        // Two promo phrases on their own score 0.5 — under the 0.6 bar.
        // The Promotions label adds 0.3 and tips it.
        const subject = 'Our fall lookbook is here';
        const body =
            'Members get an exclusive deal on the layering kit, '
            'and free shipping starts today.';
        final unlabeled = await triageOne(
          email(
            fromName: 'UrbanFit',
            fromEmail: 'hello@urbanfit.example.com',
            subject: subject,
            body: body,
          ),
        );
        final labeled = await triageOne(
          email(
            fromName: 'UrbanFit',
            fromEmail: 'hello@urbanfit.example.com',
            subject: subject,
            body: body,
            labelIds: const ['INBOX', 'CATEGORY_PROMOTIONS'],
          ),
        );
        expect(unlabeled.category, TriageCategory.other);
        expect(labeled.category, TriageCategory.likelySpam);
        expect(labeled.reason, contains('Promotions'));
      },
    );

    test('a trusted sender vetoes the spam heuristic', () async {
      const subject = 'LAST CHANCE TO REGISTER FOR SPRING — ACT NOW';
      const body = 'You must register by September 3 to keep your seat.';
      final untrusted = await triageOne(
        email(
          fromName: 'Spring Deals',
          fromEmail: 'promo@springsavings.xyz',
          subject: subject,
          body: body,
        ),
      );
      final trusted = await triageOne(
        email(
          fromName: 'Academic Advising',
          fromEmail: 'advising@statecollege.edu',
          subject: subject,
          body: body,
        ),
      );
      expect(untrusted.category, TriageCategory.likelySpam);
      expect(trusted.category, TriageCategory.deadline);
      expect(trusted.deadline, DateTime(2026, 9, 3, 23, 59));
    });

    test(
      'deadline confidence stacks keyword + date + trusted sender',
      () async {
        final trusted = await triageOne(
          email(
            fromEmail: 'e.vasquez@statecollege.edu',
            subject: 'Milestone',
            body: 'The write-up is due September 3.',
          ),
        );
        final untrusted = await triageOne(
          email(
            fromEmail: 'peer@mailbox.example.com',
            subject: 'Milestone',
            body: 'The write-up is due September 3.',
          ),
        );
        expect(trusted.confidence, 0.9); // 0.4 + 0.3 + 0.2
        expect(untrusted.confidence, 0.7); // 0.4 + 0.3
        expect(trusted.deadline, DateTime(2026, 9, 3, 23, 59));
      },
    );

    test('a past-due deadline says so in the reason', () async {
      final triaged = await triageOne(
        email(
          fromEmail: 'e.vasquez@statecollege.edu',
          subject: 'Assignment 3',
          body: 'Assignment 3 was due August 26 at 5:00 PM.',
          ago: const Duration(hours: 20),
        ),
      );
      expect(triaged.deadline, DateTime(2026, 8, 26, 17));
      expect(triaged.reason, contains('(past due)'));
    });

    test('an upcoming deadline does not say past due', () async {
      final triaged = await triageOne(
        email(
          fromEmail: 'e.vasquez@statecollege.edu',
          subject: 'Assignment 4',
          body: 'Assignment 4 is due this Friday at 11:59 PM.',
        ),
      );
      expect(triaged.deadline, DateTime(2026, 8, 28, 23, 59));
      expect(triaged.reason, isNot(contains('past due')));
    });

    test('important-person reasons name the evidence', () async {
      final triaged = await triageOne(
        email(
          fromName: 'Dr. Elena Vasquez',
          fromEmail: 'e.vasquez@statecollege.edu',
          subject: 'Your midterm grade',
          body: 'Scores are posted in the portal.',
        ),
      );
      expect(triaged.category, TriageCategory.importantPerson);
      expect(triaged.reason, contains('.edu'));
      expect(triaged.reason, contains('grade'));
    });

    test('fraud alerts outrank ordinary life updates in confidence', () async {
      final fraud = await triageOne(
        email(
          fromName: 'North Harbor Bank Security',
          fromEmail: 'security@northharbor-bank.example.com',
          subject: 'Did you just sign in from a new device?',
          body: 'We flagged it as suspicious activity and paused transfers.',
        ),
      );
      final delivery = await triageOne(
        email(
          fromName: 'ParcelPath Tracking',
          fromEmail: 'notifications@parcelpath.example.com',
          subject: 'Your package is out for delivery',
          body: 'Order PP-4471 is on the truck.',
        ),
      );
      expect(fraud.confidence, greaterThanOrEqualTo(0.85));
      expect(fraud.reason, contains('security'));
      expect(delivery.confidence, lessThan(fraud.confidence));
    });

    test('the catch-all bucket keeps a low, honest confidence', () async {
      final triaged = await triageOne(
        email(
          fromName: 'Byte-Size Weekly',
          fromEmail: 'hello@bytesizeweekly.example.com',
          subject: 'Byte-Size Weekly #142',
          body: 'This week: async primitives and three small packages.',
        ),
      );
      expect(triaged.confidence, inInclusiveRange(0.3, 0.5));
      expect(triaged.reason, 'No strong triage signals');
    });
  });

  // ===========================================================================
  // Ordering
  // ===========================================================================
  group('ordering', () {
    test('deadlines come out soonest-first', () async {
      final report = await engine.analyze([
        email(
          id: 'far',
          fromEmail: 'e.vasquez@statecollege.edu',
          subject: 'Final project',
          body: 'The final project is due September 20.',
          ago: const Duration(minutes: 10),
        ),
        email(
          id: 'near',
          fromEmail: 'e.vasquez@statecollege.edu',
          subject: 'Reading quiz',
          body: 'The quiz closes tomorrow at 5:00 PM.',
          ago: const Duration(hours: 5),
        ),
        email(
          id: 'middle',
          fromEmail: 'e.vasquez@statecollege.edu',
          subject: 'Draft',
          body: 'Drafts are due September 3.',
          ago: const Duration(hours: 1),
        ),
      ], now: kNow);

      expect(report.deadlines.map((d) => d.email.id).toList(), [
        'near',
        'middle',
        'far',
      ]);
      expect(report.deadlines.first.deadline, DateTime(2026, 8, 28, 17));
    });

    test('other buckets come out newest-first', () async {
      final report = await engine.analyze([
        email(id: 'oldest', ago: const Duration(hours: 20)),
        email(id: 'newest', ago: const Duration(minutes: 5)),
        email(id: 'middle', ago: const Duration(hours: 6)),
      ], now: kNow);

      expect(report.other.map((e) => e.email.id).toList(), [
        'newest',
        'middle',
        'oldest',
      ]);
    });
  });

  // ===========================================================================
  // Institutional domains — .edu/.gov alone is not a person
  // ===========================================================================
  group('domain-only .edu/.gov defers to life updates', () {
    test('a weather.gov flood warning is a life update, not a person', () async {
      final triaged = await triageOne(
        email(
          fromName: 'National Weather Service',
          fromEmail: 'alerts@weather.gov',
          subject: 'Flash Flood Warning until 10 PM',
          body:
              'The National Weather Service has issued a Flash Flood Warning '
              'for your area until 10 PM. Move to higher ground and take '
              'shelter now.',
        ),
      );
      expect(triaged.category, TriageCategory.lifeUpdate);
      expect(triaged.reason, contains('flood'));
      expect(triaged.reason, contains('.gov'));
    });

    test('an .edu campus-closure blast is a life update, not a person', () async {
      final triaged = await triageOne(
        email(
          fromName: 'LSU Emergency Alerts',
          fromEmail: 'emergency@lsu.edu',
          // The plan's wording was "Campus closed Friday due to weather"; the
          // word "due" next to "Friday" is deadline language, so gate 2 claims
          // that message before the important-person gate is ever reached.
          // See the regression below, which pins that pre-existing behavior.
          subject: 'Campus closed Friday',
          body:
              'All classes and offices are closed Friday. Residence halls '
              'remain open, and dining will run on a limited schedule.',
        ),
      );
      expect(triaged.category, TriageCategory.lifeUpdate);
      expect(triaged.reason, contains('closed'));
      expect(triaged.reason, contains('.edu'));
    });

    test('"closed Friday due to weather" is still owned by gate 2', () async {
      final triaged = await triageOne(
        email(
          fromName: 'LSU Emergency Alerts',
          fromEmail: 'emergency@lsu.edu',
          subject: 'Campus closed Friday due to weather',
          body:
              'All classes and offices are closed Friday. Residence halls '
              'remain open, and dining will run on a limited schedule.',
        ),
      );
      expect(triaged.category, TriageCategory.deadline);
      expect(triaged.deadline, DateTime(2026, 8, 28, 23, 59));
    });

    test('domain plus a person title still files as important person', () async {
      final triaged = await triageOne(
        email(
          fromName: 'Prof. Boyd',
          fromEmail: 'c.boyd@lsu.edu',
          subject: 'Grades posted for CSC 4402',
          body:
              'Grades for the second exam are posted in the portal. Come talk '
              'to me if the score looks off.',
        ),
      );
      expect(triaged.category, TriageCategory.importantPerson);
      expect(triaged.reason, contains('prof'));
    });

    test('a role mailbox holds even with meeting wording', () async {
      final triaged = await triageOne(
        email(
          fromName: 'University HR',
          fromEmail: 'hr@university.edu',
          subject: 'Open enrollment meeting Thursday',
          body:
              'Benefits open enrollment starts Monday. Join the overview '
              'meeting Thursday at 10 AM in the auditorium, or catch the '
              'recording afterward.',
        ),
      );
      expect(triaged.category, TriageCategory.importantPerson);
      expect(triaged.reason, contains('hr@'));
    });
  });

  // ===========================================================================
  // Synopsis
  // ===========================================================================
  group('synopsis', () {
    test('empty inbox', () async {
      final report = await engine.analyze(const [], now: kNow);
      expect(report.synopsis, 'No new emails in the last 24 hours.');
      expect(report.totalEmails, 0);
      expect(report.generatedAt, kNow);
    });

    test('names the nearest deadline and skips empty buckets', () async {
      final report = await engine.analyze([
        email(
          id: 'hw',
          fromEmail: 'e.vasquez@statecollege.edu',
          subject: 'CSC 4402 Homework 2',
          body: 'Homework 2 is due this Friday at 11:59 PM.',
        ),
        email(
          id: 'proj',
          fromEmail: 'e.vasquez@statecollege.edu',
          subject: 'Project proposal',
          body: 'Proposals are due September 3.',
        ),
        email(
          id: 'news',
          fromName: 'Byte-Size Weekly',
          fromEmail: 'hello@bytesizeweekly.example.com',
          subject: 'Byte-Size Weekly #142',
          body: 'This week: async primitives.',
        ),
      ], now: kNow);

      expect(
        report.synopsis,
        'You received 3 emails in the last 24 hours. '
        "2 have upcoming deadlines — the nearest is 'CSC 4402 Homework 2' "
        'due Fri, Aug 28 at 11:59 PM.',
      );
      // Empty buckets must not be narrated.
      expect(report.synopsis, isNot(contains('spam')));
      expect(report.synopsis, isNot(contains('life update')));
      expect(report.synopsis, isNot(contains('professors')));
    });

    test('mentions every non-empty bucket', () async {
      final report = await engine.analyze(
        DemoEmailSource.buildInbox(kNow),
        now: kNow,
      );
      expect(
        report.synopsis,
        'You received 15 emails in the last 24 hours. '
        "4 have upcoming deadlines — the nearest is "
        "'Quiz 1 for CSC 4402 is now available' due Fri, Aug 28 at 5:00 PM. "
        '1 message from your professors or work needs attention. '
        '4 life updates, including Flash Flood Watch for your area until '
        '10 PM. '
        '4 messages look like spam and were filtered to the bottom.',
      );
    });

    test('an all-routine inbox still gets a second sentence', () async {
      final report = await engine.analyze([
        email(id: 'a', subject: 'Lunch?', body: 'Want to grab lunch?'),
        email(id: 'b', subject: 'Photos', body: 'Here are the photos.'),
      ], now: kNow);
      expect(
        report.synopsis,
        'You received 2 emails in the last 24 hours. '
        'Nothing urgent — all 2 look routine.',
      );
    });
  });

  // ===========================================================================
  // Demo inbox ground truth — the engine's contract, spelled out.
  // ===========================================================================
  group('DemoEmailSource ground truth', () {
    test('all 15 demo emails land where they are supposed to', () async {
      final source = DemoEmailSource(clock: () => kNow);
      final emails = await source.fetchLast24h();
      final report = await engine.analyze(emails, now: kNow);

      final byId = <String, TriagedEmail>{
        for (final t in [
          ...report.deadlines,
          ...report.importantPeople,
          ...report.lifeUpdates,
          ...report.likelySpam,
          ...report.other,
        ])
          t.email.id: t,
      };

      // id -> (category, confidence, deadline)
      final expected = <String, (TriageCategory, double, DateTime?)>{
        'demo-01': (
          TriageCategory.deadline,
          0.9,
          DateTime(2026, 8, 28, 23, 59),
        ),
        'demo-02': (TriageCategory.deadline, 0.9, DateTime(2026, 8, 28, 17)),
        'demo-03': (TriageCategory.importantPerson, 0.8, null),
        'demo-04': (TriageCategory.deadline, 0.9, DateTime(2026, 9, 3, 23, 59)),
        'demo-05': (TriageCategory.lifeUpdate, 0.75, null),
        'demo-06': (TriageCategory.lifeUpdate, 0.7, null),
        'demo-07': (TriageCategory.lifeUpdate, 0.9, null),
        'demo-08': (TriageCategory.lifeUpdate, 0.6, null),
        'demo-09': (TriageCategory.deadline, 0.7, DateTime(2026, 9, 8, 23, 59)),
        'demo-10': (TriageCategory.likelySpam, 0.95, null),
        'demo-11': (TriageCategory.likelySpam, 0.95, null),
        'demo-12': (TriageCategory.likelySpam, 0.95, null),
        'demo-13': (TriageCategory.likelySpam, 0.75, null),
        'demo-14': (TriageCategory.other, 0.4, null),
        'demo-15': (TriageCategory.other, 0.4, null),
      };

      expect(emails.length, 15);
      expect(report.totalEmails, 15);
      expect(byId.keys.toSet(), expected.keys.toSet());

      expected.forEach((id, want) {
        final got = byId[id]!;
        expect(
          got.category,
          want.$1,
          reason: '$id (${got.email.subject}) -> ${got.reason}',
        );
        expect(got.confidence, want.$2, reason: '$id confidence');
        expect(got.deadline, want.$3, reason: '$id deadline');
      });

      expect(report.deadlines.length, 4);
      expect(report.importantPeople.length, 1);
      expect(report.lifeUpdates.length, 4);
      expect(report.likelySpam.length, 4);
      expect(report.other.length, 2);
      expect(report.deadlines.map((d) => d.email.id).toList(), [
        'demo-02',
        'demo-01',
        'demo-04',
        'demo-09',
      ]);
    });

    test('demo timestamps ride the injected clock', () async {
      final source = DemoEmailSource(clock: () => kNow);
      final emails = await source.fetchLast24h();
      for (final e in emails) {
        expect(
          e.receivedAt.isAfter(kNow.subtract(const Duration(hours: 24))),
          isTrue,
        );
        expect(e.receivedAt.isBefore(kNow), isTrue);
      }
      // Newest first.
      for (var i = 1; i < emails.length; i++) {
        expect(
          emails[i].receivedAt.isBefore(emails[i - 1].receivedAt),
          isTrue,
          reason: '${emails[i].id} should be older than ${emails[i - 1].id}',
        );
      }
    });

    test('two runs over the demo inbox agree exactly', () async {
      final emails = DemoEmailSource.buildInbox(kNow);
      final first = await engine.analyze(emails, now: kNow);
      final second = await engine.analyze(emails, now: kNow);
      expect(first.generatedAt, second.generatedAt);
      expect(first.synopsis, second.synopsis);
      expect(
        first.deadlines.map((d) => '${d.email.id}:${d.deadline}').toList(),
        second.deadlines.map((d) => '${d.email.id}:${d.deadline}').toList(),
      );
    });
  });
}
