import 'package:email_triage_app/triage/deadline_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Thursday, 27 August 2026 at 12:00 local. Every case below reads against
/// this instant unless it names its own reference.
final DateTime kNow = DateTime(2026, 8, 27, 12);

class _Case {
  const _Case(this.name, this.text, this.expected, {this.reference});

  final String name;
  final String text;
  final DateTime? expected;
  final DateTime? reference;
}

void main() {
  const extractor = DeadlineExtractor();

  final cases = <_Case>[
    // --- explicit dates -----------------------------------------------------
    _Case(
      'month name + day',
      'Homework 2 is due September 3.',
      DateTime(2026, 9, 3, 23, 59),
    ),
    _Case(
      'abbreviated month with ordinal and a time',
      'Please submit the form by Sep 3rd at 5pm.',
      DateTime(2026, 9, 3, 17),
    ),
    _Case(
      'slash date without a year',
      'Turn it in by 9/3, no exceptions.',
      DateTime(2026, 9, 3, 23, 59),
    ),
    _Case(
      'slash date with a full year and a 12-hour time',
      'The window closes 09/03/2026 at 11:59 PM.',
      DateTime(2026, 9, 3, 23, 59),
    ),
    _Case(
      'iso date',
      'Final report due 2026-09-03.',
      DateTime(2026, 9, 3, 23, 59),
    ),

    // --- weekdays -----------------------------------------------------------
    _Case(
      'this Friday with an explicit time',
      'The essay is due this Friday at 11:59 PM.',
      DateTime(2026, 8, 28, 23, 59),
    ),
    _Case(
      'bare "by Friday" defaults to 11:59 PM',
      'Please RSVP by Friday.',
      DateTime(2026, 8, 28, 23, 59),
    ),
    _Case(
      'next Monday is the following calendar week',
      'Kickoff is next Monday.',
      DateTime(2026, 8, 31, 23, 59),
    ),
    _Case(
      'next Friday is a week past this Friday',
      'Grades post next Friday.',
      DateTime(2026, 9, 4, 23, 59),
    ),

    // --- relative words -----------------------------------------------------
    _Case('tomorrow', 'Quiz 1 closes tomorrow.', DateTime(2026, 8, 28, 23, 59)),
    _Case('today', 'Submit it today please.', DateTime(2026, 8, 27, 23, 59)),
    _Case(
      'tonight resolves to 9 PM',
      'Upload it tonight.',
      DateTime(2026, 8, 27, 21),
    ),
    _Case(
      'EOD resolves to 5 PM today',
      'Send it by EOD.',
      DateTime(2026, 8, 27, 17),
    ),
    _Case(
      'end of day, spelled out, on a named day',
      'It is due Friday, end of day.',
      DateTime(2026, 8, 28, 17),
    ),
    _Case(
      'midnight resolves to 11:59 PM today',
      'Due by midnight.',
      DateTime(2026, 8, 27, 23, 59),
    ),
    _Case(
      'bare clock time with no date anchors to today',
      'Drop it off at 5pm.',
      DateTime(2026, 8, 27, 17),
    ),

    // --- year rollover, past due, multiples, negatives ----------------------
    _Case(
      'January seen in December rolls into next year',
      'Applications open January 5.',
      DateTime(2027, 1, 5, 23, 59),
      reference: DateTime(2026, 12, 20, 9),
    ),
    _Case(
      'yesterday-ish date stays in the current year (past due)',
      'Assignment 3 was due August 26 at 5:00 PM.',
      DateTime(2026, 8, 26, 17),
    ),
    _Case(
      'two dates: the soonest wins',
      'Two options: due 9/10 or 9/3, pick one.',
      DateTime(2026, 9, 3, 23, 59),
    ),
    _Case(
      'a stray time far from the date is not merged',
      'The paper is due September 3. Unrelated: my office hours moved, so '
          'I am now in Coates 218 from 2 to 4 PM on drop-in days.',
      DateTime(2026, 9, 3, 23, 59),
    ),
    const _Case('no date at all', 'Let me know when you get a chance.', null),
    const _Case(
      'a bare number is not a date',
      'Order 4402 shipped with 3 items.',
      null,
    ),
  ];

  group('DeadlineExtractor.extract', () {
    for (final c in cases) {
      test(c.name, () {
        expect(
          extractor.extract(c.text, reference: c.reference ?? kNow),
          c.expected,
          reason: c.text,
        );
      });
    }
  });

  test('is deterministic — same input, same answer', () {
    const text = 'Submit the lab report by this Friday at 11:59 PM.';
    final first = extractor.extract(text, reference: kNow);
    final second = extractor.extract(text, reference: kNow);
    expect(first, second);
    expect(first, DateTime(2026, 8, 28, 23, 59));
  });
}
