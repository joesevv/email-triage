import '../models/email_message.dart';

/// A source of the user's last-24-hours emails (real Gmail, demo inbox, or stub).
abstract class EmailSource {
  Future<List<EmailMessage>> fetchLast24h();
}
