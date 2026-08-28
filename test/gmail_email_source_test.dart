import 'dart:convert';

import 'package:email_triage_app/models/email_message.dart';
import 'package:email_triage_app/services/gmail_email_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/gmail/v1.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Fixed instants so the internalDate round-trip is exact in any time zone.
final DateTime kNewest = DateTime(2026, 8, 27, 11, 30);
final DateTime kMiddle = DateTime(2026, 8, 27, 9, 15);
final DateTime kOldest = DateTime(2026, 8, 27, 2, 5);

String b64(String value) => base64Url.encode(utf8.encode(value));

String epoch(DateTime at) => '${at.millisecondsSinceEpoch}';

/// text/plain buried under multipart/alternative, itself under
/// multipart/mixed — the shape that breaks a non-recursive walk.
Map<String, Object?> nestedMultipartMessage() => <String, Object?>{
  'id': 'm-nested',
  'internalDate': epoch(kMiddle),
  'labelIds': <String>['INBOX', 'UNREAD'],
  'snippet': 'Grades &amp; feedback are posted &#39;in the portal&#39;.',
  'payload': <String, Object?>{
    'mimeType': 'multipart/mixed',
    'headers': <Map<String, String>>[
      {'name': 'From', 'value': '"Dr. Elena Vasquez" <e.vasquez@statecollege.edu>'},
      {'name': 'Subject', 'value': 'Homework 2 clarifications'},
      {'name': 'Date', 'value': 'Thu, 27 Aug 2026 09:15:00 -0500'},
    ],
    'parts': <Map<String, Object?>>[
      <String, Object?>{
        'mimeType': 'multipart/alternative',
        'parts': <Map<String, Object?>>[
          <String, Object?>{
            'mimeType': 'text/plain; charset="UTF-8"',
            'body': <String, Object?>{
              'data': b64(
                'Normalize to 3NF, not BCNF. Everything is due Friday at '
                '11:59 PM.',
              ),
            },
          },
          <String, Object?>{
            'mimeType': 'text/html',
            'body': <String, Object?>{
              'data': b64('<p>Normalize to <b>3NF</b>.</p>'),
            },
          },
        ],
      },
      <String, Object?>{
        'mimeType': 'application/pdf',
        'filename': 'rubric.pdf',
        'body': <String, Object?>{'attachmentId': 'att-1'},
      },
    ],
  },
};

/// HTML only: the tag-stripping fallback has to produce the text. Also a bare
/// address in From, no Subject header, and a SPAM label with no UNREAD.
Map<String, Object?> htmlOnlyMessage() => <String, Object?>{
  'id': 'm-html',
  'internalDate': epoch(kOldest),
  'labelIds': <String>['SPAM'],
  'snippet': 'Claim your prize',
  'payload': <String, Object?>{
    'mimeType': 'text/html',
    'headers': <Map<String, String>>[
      {'name': 'From', 'value': 'records@campusdata.example.com'},
    ],
    'body': <String, Object?>{
      'data': b64(
        '<html><head><style>.x{color:red}</style>'
        '<script>alert("hi")</script></head>'
        '<body><p>You &amp; a guest have won.</p>'
        '<div>Reply to claim   your seat.</div></body></html>',
      ),
    },
  },
};

/// Plain single-part message with an unquoted display name.
Map<String, Object?> plainMessage() => <String, Object?>{
  'id': 'm-plain',
  'internalDate': epoch(kNewest),
  'labelIds': <String>['INBOX', 'UNREAD', 'CATEGORY_PERSONAL'],
  'snippet': 'Moving the huddle',
  'payload': <String, Object?>{
    'mimeType': 'text/plain',
    'headers': <Map<String, String>>[
      {
        'name': 'From',
        'value': 'Marcus Webb <marcus.webb@brightsidecoffee.example.com>',
      },
    ],
    'body': <String, Object?>{
      'data': b64('Moving our team meeting from 8 AM to 9 AM on Monday.'),
    },
  },
};

void main() {
  late List<Uri> requested;

  /// Serves the three fixtures above, recording every URL it is asked for.
  GmailEmailSource buildSource({List<Map<String, Object?>>? messages}) {
    requested = <Uri>[];
    final List<Map<String, Object?>> fixtures =
        messages ??
        <Map<String, Object?>>[
          nestedMultipartMessage(),
          htmlOnlyMessage(),
          plainMessage(),
        ];

    final MockClient client = MockClient((http.Request request) async {
      requested.add(request.url);
      final String path = request.url.path;
      if (path.endsWith('/messages')) {
        return http.Response(
          jsonEncode(<String, Object?>{
            'messages': <Map<String, Object?>>[
              for (final Map<String, Object?> m in fixtures)
                <String, Object?>{'id': m['id'], 'threadId': 't-${m['id']}'},
            ],
            'resultSizeEstimate': fixtures.length,
          }),
          200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      }
      final String id = path.split('/').last;
      final Map<String, Object?> hit = fixtures.firstWhere(
        (Map<String, Object?> m) => m['id'] == id,
      );
      return http.Response(
        jsonEncode(hit),
        200,
        headers: <String, String>{
          'content-type': 'application/json; charset=utf-8',
        },
      );
    });

    return GmailEmailSource(GmailApi(client));
  }

  group('request shape', () {
    test('list asks for the last day, keeps spam, drops trash', () async {
      await buildSource().fetchLast24h();

      final Uri listing = requested.first;
      expect(listing.path, endsWith('/gmail/v1/users/me/messages'));
      expect(listing.queryParameters['q'], 'newer_than:1d -in:trash');
      expect(listing.queryParameters['includeSpamTrash'], 'true');
      expect(listing.queryParameters['maxResults'], '100');
    });

    test('every get asks for the full message', () async {
      await buildSource().fetchLast24h();

      final List<Uri> gets = requested.skip(1).toList();
      expect(gets, hasLength(3));
      for (final Uri get in gets) {
        expect(get.queryParameters['format'], 'full');
      }
      expect(
        gets.map((Uri u) => u.path.split('/').last).toSet(),
        <String>{'m-nested', 'm-html', 'm-plain'},
      );
    });
  });

  group('mapping', () {
    test('newest first, whatever order the list came back in', () async {
      final List<EmailMessage> emails = await buildSource().fetchLast24h();
      expect(emails.map((EmailMessage e) => e.id).toList(), <String>[
        'm-plain',
        'm-nested',
        'm-html',
      ]);
    });

    test('nested text/plain wins over the sibling text/html', () async {
      final EmailMessage email = (await buildSource().fetchLast24h())
          .firstWhere((EmailMessage e) => e.id == 'm-nested');

      expect(
        email.body,
        'Normalize to 3NF, not BCNF. Everything is due Friday at 11:59 PM.',
      );
      expect(email.body, isNot(contains('<b>')));
    });

    test('a quoted display name and its address are split apart', () async {
      final EmailMessage email = (await buildSource().fetchLast24h())
          .firstWhere((EmailMessage e) => e.id == 'm-nested');

      expect(email.fromName, 'Dr. Elena Vasquez');
      expect(email.fromEmail, 'e.vasquez@statecollege.edu');
      expect(email.subject, 'Homework 2 clarifications');
    });

    test('internalDate becomes the received timestamp', () async {
      final EmailMessage email = (await buildSource().fetchLast24h())
          .firstWhere((EmailMessage e) => e.id == 'm-nested');

      expect(email.receivedAt, kMiddle);
    });

    test('UNREAD drives isUnread and labels survive intact', () async {
      final List<EmailMessage> emails = await buildSource().fetchLast24h();
      final EmailMessage unread = emails.firstWhere(
        (EmailMessage e) => e.id == 'm-nested',
      );
      final EmailMessage spam = emails.firstWhere(
        (EmailMessage e) => e.id == 'm-html',
      );

      expect(unread.isUnread, isTrue);
      expect(unread.labelIds, containsAll(<String>['INBOX', 'UNREAD']));
      expect(spam.isUnread, isFalse);
      expect(spam.labelIds, contains('SPAM'));
    });

    test('the snippet is HTML-entity decoded', () async {
      final EmailMessage email = (await buildSource().fetchLast24h())
          .firstWhere((EmailMessage e) => e.id == 'm-nested');

      expect(email.snippet, "Grades & feedback are posted 'in the portal'.");
    });

    test('an HTML-only body is stripped down to its text', () async {
      final EmailMessage email = (await buildSource().fetchLast24h())
          .firstWhere((EmailMessage e) => e.id == 'm-html');

      expect(email.body, 'You & a guest have won. Reply to claim your seat.');
      expect(email.body, isNot(contains('<')));
      expect(email.body, isNot(contains('alert')));
      expect(email.body, isNot(contains('color:red')));
    });

    test('a bare From address falls back to its local part', () async {
      final EmailMessage email = (await buildSource().fetchLast24h())
          .firstWhere((EmailMessage e) => e.id == 'm-html');

      expect(email.fromName, 'records');
      expect(email.fromEmail, 'records@campusdata.example.com');
    });

    test('a missing Subject header reads "(no subject)"', () async {
      final EmailMessage email = (await buildSource().fetchLast24h())
          .firstWhere((EmailMessage e) => e.id == 'm-plain');

      expect(email.subject, '(no subject)');
      expect(email.fromName, 'Marcus Webb');
      expect(email.fromEmail, 'marcus.webb@brightsidecoffee.example.com');
    });
  });

  group('errors', () {
    test('a 401 becomes the reconnect instruction, not a stack', () async {
      final MockClient client = MockClient((http.Request request) async {
        return http.Response(
          jsonEncode(<String, Object?>{
            'error': <String, Object?>{
              'code': 401,
              'message': 'Invalid Credentials',
              'status': 'UNAUTHENTICATED',
            },
          }),
          401,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });
      final GmailEmailSource source = GmailEmailSource(GmailApi(client));

      await expectLater(
        source.fetchLast24h(),
        throwsA(
          isA<Exception>().having(
            (Exception e) => e.toString(),
            'message',
            contains(
              'Gmail session expired — tap Connect Gmail to sign in again.',
            ),
          ),
        ),
      );
    });

    test('a 500 is readable and keeps the server message', () async {
      final MockClient client = MockClient((http.Request request) async {
        return http.Response(
          jsonEncode(<String, Object?>{
            'error': <String, Object?>{
              'code': 500,
              'message': 'Backend Error',
            },
          }),
          500,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });
      final GmailEmailSource source = GmailEmailSource(GmailApi(client));

      await expectLater(
        source.fetchLast24h(),
        throwsA(
          isA<Exception>().having(
            (Exception e) => e.toString(),
            'message',
            allOf(
              contains('Backend Error'),
              isNot(contains('#0 ')),
            ),
          ),
        ),
      );
    });
  });
}
