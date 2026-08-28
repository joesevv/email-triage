import 'dart:convert';

import 'package:googleapis/gmail/v1.dart';
import 'package:http/http.dart' as http;

import '../models/email_message.dart';
import 'email_source.dart';

/// Reads the last 24 hours of Gmail through the read-only Gmail API and maps
/// each message onto [EmailMessage].
///
/// The [GmailApi] is injected so tests can drive it with a mock HTTP client;
/// nothing here reaches the network on its own.
class GmailEmailSource implements EmailSource {
  GmailEmailSource(this.api);

  final GmailApi api;

  /// `-in:trash` drops deleted mail, while `includeSpamTrash` keeps whatever
  /// Gmail filed as SPAM — the triage engine trusts that label absolutely.
  static const String _query = 'newer_than:1d -in:trash';
  static const int _maxResults = 100;

  /// messages.list only returns ids, so every message needs its own get.
  /// Eight at a time keeps the inbox fast without hammering the quota.
  static const int _batchSize = 8;

  /// Bodies are only ever read by the heuristics; anything past this is noise.
  static const int _maxBodyChars = 4000;

  static const String _sessionExpired =
      'Gmail session expired — tap Connect Gmail to sign in again.';

  @override
  Future<List<EmailMessage>> fetchLast24h() async {
    try {
      final ListMessagesResponse listing = await api.users.messages.list(
        'me',
        q: _query,
        includeSpamTrash: true,
        maxResults: _maxResults,
      );

      final List<String> ids = <String>[
        for (final Message stub in listing.messages ?? const <Message>[])
          if (stub.id != null) stub.id!,
      ];

      final List<EmailMessage> emails = <EmailMessage>[];
      for (int start = 0; start < ids.length; start += _batchSize) {
        final int end = start + _batchSize < ids.length
            ? start + _batchSize
            : ids.length;
        final List<Message> batch = await Future.wait(
          ids
              .sublist(start, end)
              .map(
                (String id) =>
                    api.users.messages.get('me', id, format: 'full'),
              ),
        );
        emails.addAll(batch.map(_toEmailMessage));
      }

      emails.sort(
        (EmailMessage a, EmailMessage b) =>
            b.receivedAt.compareTo(a.receivedAt),
      );
      return emails;
    } on DetailedApiRequestError catch (error) {
      throw Exception(_describeApiError(error));
    } on ApiRequestError catch (error) {
      throw Exception(
        'Gmail returned an error: ${error.message ?? 'unknown failure'}',
      );
    } on http.ClientException catch (error) {
      throw Exception(
        "Couldn't reach Gmail (${error.message}). Check your connection "
        'and try again.',
      );
    }
  }

  String _describeApiError(DetailedApiRequestError error) {
    final String detail = (error.message ?? '').toLowerCase();
    final bool expired =
        error.status == 401 ||
        detail.contains('invalid credentials') ||
        detail.contains('invalid_grant') ||
        detail.contains('invalid authentication');
    if (expired) {
      return _sessionExpired;
    }
    if (error.status == 403) {
      return 'Gmail refused the request (${error.message ?? 'forbidden'}). '
          'Make sure the Gmail API is enabled and the read-only scope was '
          'granted.';
    }
    return 'Gmail returned an error'
        '${error.status == null ? '' : ' (${error.status})'}: '
        '${error.message ?? 'unknown failure'}';
  }

  // --- mapping ---------------------------------------------------------------

  EmailMessage _toEmailMessage(Message message) {
    final Map<String, String> headers = _headers(message.payload);
    final _Sender sender = _parseFrom(headers['from'] ?? '');
    final List<String> labelIds = message.labelIds ?? const <String>[];
    final String snippet = _decodeEntities(message.snippet ?? '');

    return EmailMessage(
      id: message.id ?? '',
      fromName: sender.name,
      fromEmail: sender.email,
      subject: headers['subject'] ?? '(no subject)',
      snippet: snippet,
      body: _extractBody(message.payload, snippet),
      receivedAt: DateTime.fromMillisecondsSinceEpoch(
        int.parse(message.internalDate!),
      ),
      labelIds: labelIds,
      isUnread: labelIds.contains('UNREAD'),
    );
  }

  /// Header names lower-cased, first occurrence wins.
  Map<String, String> _headers(MessagePart? payload) {
    final Map<String, String> headers = <String, String>{};
    for (final MessagePartHeader header
        in payload?.headers ?? const <MessagePartHeader>[]) {
      final String? name = header.name?.toLowerCase();
      if (name == null || headers.containsKey(name)) {
        continue;
      }
      headers[name] = header.value ?? '';
    }
    return headers;
  }

  /// `Display Name <addr@x.com>` or a bare address. With no display name the
  /// address's local part stands in, so the UI never shows a blank sender.
  _Sender _parseFrom(String raw) {
    String name = '';
    String address = raw.trim();

    final RegExpMatch? angled = RegExp(
      r'^(.*)<([^>]*)>[^>]*$',
    ).firstMatch(address);
    if (angled != null) {
      name = angled.group(1)!.trim();
      address = angled.group(2)!.trim();
    }
    if (name.length >= 2 && name.startsWith('"') && name.endsWith('"')) {
      name = name.substring(1, name.length - 1).trim();
    }
    name = _decodeEntities(name);
    if (name.isEmpty) {
      final int at = address.indexOf('@');
      name = at > 0 ? address.substring(0, at) : address;
    }
    return _Sender(name, address);
  }

  // --- body ------------------------------------------------------------------

  String _extractBody(MessagePart? payload, String snippet) {
    if (payload != null) {
      final MessagePart? plain = _findPart(payload, 'text/plain');
      if (plain != null) {
        final String text = _decodePart(plain);
        if (text.trim().isNotEmpty) {
          return _cap(text);
        }
      }
      final MessagePart? html = _findPart(payload, 'text/html');
      if (html != null) {
        final String text = _stripHtml(_decodePart(html));
        if (text.isNotEmpty) {
          return _cap(text);
        }
      }
    }
    return _cap(snippet);
  }

  /// Depth-first: a `text/plain` leaf nested under `multipart/alternative`
  /// inside `multipart/mixed` still gets found.
  MessagePart? _findPart(MessagePart part, String mimeType) {
    final String mime = (part.mimeType ?? '').toLowerCase();
    final String? data = part.body?.data;
    if (mime.startsWith(mimeType) && data != null && data.isNotEmpty) {
      return part;
    }
    for (final MessagePart child in part.parts ?? const <MessagePart>[]) {
      final MessagePart? hit = _findPart(child, mimeType);
      if (hit != null) {
        return hit;
      }
    }
    return null;
  }

  /// `dataAsBytes` is the generated getter; it already handles Gmail's
  /// base64url alphabet, so nothing is hand-rolled here.
  String _decodePart(MessagePart part) {
    try {
      return utf8.decode(part.body!.dataAsBytes, allowMalformed: true);
    } on FormatException {
      return '';
    }
  }

  String _stripHtml(String html) {
    final String withoutBlocks = html
        .replaceAll(
          RegExp(
            r'<(script|style)[^>]*>[\s\S]*?</\1\s*>',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|tr|h\d)\s*>', caseSensitive: false), '\n');
    final String text = withoutBlocks.replaceAll(RegExp(r'<[^>]*>'), ' ');
    return _decodeEntities(text).replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _decodeEntities(String value) => value
      .replaceAll('&#39;', "'")
      .replaceAll('&quot;', '"')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&');

  String _cap(String value) => value.length <= _maxBodyChars
      ? value
      : value.substring(0, _maxBodyChars);
}

class _Sender {
  const _Sender(this.name, this.email);

  final String name;
  final String email;
}
