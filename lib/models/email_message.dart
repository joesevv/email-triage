class EmailMessage {
  final String id;
  final String fromName;
  final String fromEmail;
  final String subject;
  final String snippet;
  final String body;
  final DateTime receivedAt;
  final List<String> labelIds;
  final bool isUnread;

  const EmailMessage({
    required this.id,
    required this.fromName,
    required this.fromEmail,
    required this.subject,
    required this.snippet,
    required this.body,
    required this.receivedAt,
    this.labelIds = const [],
    this.isUnread = true,
  });
}
