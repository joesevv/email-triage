import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/locator.dart';
import '../theme.dart';
import 'home_screen.dart';

/// Entry point: connect a real Gmail account or open the sample inbox.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  bool _connecting = false;

  Future<void> _connectGmail() async {
    setState(() => _connecting = true);
    try {
      final AuthState state = await Services.auth.signIn();
      if (!mounted) {
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) =>
              HomeScreen(mode: InboxMode.gmail, auth: state),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showMessage(describeError(error));
    } finally {
      if (mounted) {
        setState(() => _connecting = false);
      }
    }
  }

  void _openSampleInbox() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            const HomeScreen(mode: InboxMode.demo, auth: AuthState.signedOut),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Email Triage',
                    textAlign: TextAlign.center,
                    style: text.headlineMedium,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Sort the last 24 hours of your inbox into what actually '
                    'needs you.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      color: MetaColors.mutedText,
                    ),
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: _connecting ? null : _connectGmail,
                    child: _connecting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: MetaColors.onPrimary,
                            ),
                          )
                        : const Text('Connect Gmail'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _connecting ? null : _openSampleInbox,
                    child: const Text('Try with sample inbox'),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Read-only access. Analysis happens on your device.',
                    textAlign: TextAlign.center,
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Turns anything thrown by a service into something worth showing a user.
String describeError(Object error) {
  if (error is AuthUnavailable) {
    return error.message;
  }
  final String message = error.toString();
  const String prefix = 'Exception: ';
  return message.startsWith(prefix)
      ? message.substring(prefix.length)
      : message;
}
