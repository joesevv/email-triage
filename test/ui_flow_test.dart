import 'package:email_triage_app/main.dart';
import 'package:email_triage_app/models/email_message.dart';
import 'package:email_triage_app/models/triage_report.dart';
import 'package:email_triage_app/services/email_source.dart';
import 'package:email_triage_app/services/locator.dart';
import 'package:email_triage_app/services/triage_analyzer.dart';
import 'package:email_triage_app/widgets/email_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUp(() {
    // Never let Lato hit the network from a test; fallback fonts are fine.
    GoogleFonts.config.allowRuntimeFetching = false;

    // Reset the locator so test order can never matter.
    Services.auth = StubAuthService();
    Services.demoSource = StubEmailSource();
    Services.gmailSource = null;
    Services.analyzer = StubTriageAnalyzer();
  });

  testWidgets('ConnectScreen shows both entry points and the privacy note', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await tester.pumpWidget(const EmailTriageApp());

    expect(find.text('Email Triage'), findsOneWidget);
    expect(
      find.widgetWithText(ElevatedButton, 'Connect Gmail'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(OutlinedButton, 'Try with sample inbox'),
      findsOneWidget,
    );
    expect(
      find.text('Read-only access. Analysis happens on your device.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Connect Gmail surfaces the AuthUnavailable message in a SnackBar',
    (WidgetTester tester) async {
      useTallSurface(tester);
      await tester.pumpWidget(const EmailTriageApp());

      await tester.tap(find.text('Connect Gmail'));
      await tester.pump(); // let signIn() reject
      await tester.pump(); // kick off the SnackBar animation
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.text(
          'Gmail connect is not wired up in this build yet. '
          'Try the sample inbox.',
        ),
        findsOneWidget,
      );
      // Still on ConnectScreen.
      expect(
        find.widgetWithText(ElevatedButton, 'Connect Gmail'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Sample inbox lands on HomeScreen with the triage button', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await tester.pumpWidget(const EmailTriageApp());

    await tester.tap(find.text('Try with sample inbox'));
    await tester.pumpAndSettle();

    expect(find.text('Sample inbox'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Email Triage'), findsOneWidget);
    expect(find.text('Analyzes your last 24 hours of email'), findsOneWidget);
  });

  testWidgets('demo flow produces a report with an Everything Else section', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    await openSampleHome(tester);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Email Triage'));
    await tester.pumpAndSettle();

    expect(find.text('Triage Results'), findsOneWidget);
    expect(find.text('Synopsis'), findsOneWidget);
    expect(
      find.text('Stub analyzer: 3 emails received in the last 24 hours.'),
      findsOneWidget,
    );

    // "Everything Else" ships collapsed: header + count badge, no cards yet.
    expect(find.text('Everything Else'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.byType(EmailCard), findsNothing);

    await tester.tap(find.text('Everything Else'));
    await tester.pumpAndSettle();
    expect(find.byType(EmailCard), findsNWidgets(3));
  });

  testWidgets('every category renders, deadline badge shows, spam expands', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    final DateTime deadlineAt = DateTime.now().add(
      const Duration(days: 2, hours: 3),
    );
    Services.analyzer = _EveryCategoryAnalyzer(deadlineAt);

    await openSampleHome(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Email Triage'));
    await tester.pumpAndSettle();

    expect(find.text('Deadlines'), findsOneWidget);
    expect(find.text('Teachers & Work'), findsOneWidget);
    expect(find.text('Life Updates'), findsOneWidget);
    expect(find.text('Likely Spam'), findsOneWidget);
    expect(find.text('Everything Else'), findsOneWidget);

    // Deadline badge: "Due <EEE, MMM d · h:mm a> · in 2d".
    expect(find.textContaining('Due '), findsOneWidget);
    expect(find.textContaining('in 2d'), findsOneWidget);

    // First three sections expanded, last two collapsed.
    expect(find.byType(EmailCard), findsNWidgets(3));
    expect(find.text('You have won a cruise'), findsNothing);

    await tester.tap(find.text('Likely Spam'));
    await tester.pumpAndSettle();

    expect(find.text('You have won a cruise'), findsOneWidget);
    expect(find.byType(EmailCard), findsNWidgets(4));
  });

  testWidgets('an all-empty report shows the empty state', (
    WidgetTester tester,
  ) async {
    useTallSurface(tester);
    Services.demoSource = _EmptyEmailSource();
    Services.analyzer = _EmptyAnalyzer();

    await openSampleHome(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Email Triage'));
    await tester.pumpAndSettle();

    expect(find.text('Nothing to triage'), findsOneWidget);
    expect(find.byType(EmailCard), findsNothing);
    expect(find.text('Deadlines'), findsNothing);
    expect(find.text('Everything Else'), findsNothing);
  });
}

/// Results screens are tall; give the test viewport room so the lazy ListView
/// builds every section.
void useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> openSampleHome(WidgetTester tester) async {
  await tester.pumpWidget(const EmailTriageApp());
  await tester.tap(find.text('Try with sample inbox'));
  await tester.pumpAndSettle();
}

EmailMessage _message(String id, String subject, DateTime receivedAt) {
  return EmailMessage(
    id: id,
    fromName: '$id sender',
    fromEmail: '$id@example.com',
    subject: subject,
    snippet: 'Snippet for $subject.',
    body: 'Body for $subject.',
    receivedAt: receivedAt,
  );
}

/// Returns exactly one email in every category, with a real deadline date.
class _EveryCategoryAnalyzer implements TriageAnalyzer {
  final DateTime deadlineAt;

  _EveryCategoryAnalyzer(this.deadlineAt);

  @override
  Future<TriageReport> analyze(
    List<EmailMessage> emails, {
    DateTime? now,
  }) async {
    final DateTime ts = now ?? DateTime.now();

    TriagedEmail item(
      String id,
      String subject,
      TriageCategory category, {
      DateTime? deadline,
    }) {
      return TriagedEmail(
        email: _message(id, subject, ts),
        category: category,
        confidence: 0.9,
        reason: '$id reason',
        deadline: deadline,
      );
    }

    return TriageReport(
      generatedAt: ts,
      totalEmails: 5,
      synopsis: 'One email in each bucket.',
      deadlines: <TriagedEmail>[
        item(
          'deadline',
          'Paper due Friday',
          TriageCategory.deadline,
          deadline: deadlineAt,
        ),
      ],
      importantPeople: <TriagedEmail>[
        item('teacher', 'Office hours moved', TriageCategory.importantPerson),
      ],
      lifeUpdates: <TriagedEmail>[
        item('life', 'Package delivered', TriageCategory.lifeUpdate),
      ],
      likelySpam: <TriagedEmail>[
        item('spam', 'You have won a cruise', TriageCategory.likelySpam),
      ],
      other: <TriagedEmail>[
        item('other', 'Newsletter roundup', TriageCategory.other),
      ],
    );
  }
}

class _EmptyEmailSource implements EmailSource {
  @override
  Future<List<EmailMessage>> fetchLast24h() async => <EmailMessage>[];
}

class _EmptyAnalyzer implements TriageAnalyzer {
  @override
  Future<TriageReport> analyze(
    List<EmailMessage> emails, {
    DateTime? now,
  }) async {
    return TriageReport(
      generatedAt: now ?? DateTime.now(),
      totalEmails: emails.length,
      synopsis: 'Nothing came in over the last 24 hours.',
      deadlines: const <TriagedEmail>[],
      importantPeople: const <TriagedEmail>[],
      lifeUpdates: const <TriagedEmail>[],
      likelySpam: const <TriagedEmail>[],
      other: const <TriagedEmail>[],
    );
  }
}
