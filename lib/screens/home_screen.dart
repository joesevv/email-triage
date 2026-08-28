import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/email_message.dart';
import '../models/triage_report.dart';
import '../services/auth_service.dart';
import '../services/email_source.dart';
import '../services/locator.dart';
import '../theme.dart';
import 'connect_screen.dart';
import 'results_screen.dart';

/// Which inbox the home screen is pointed at.
enum InboxMode { demo, gmail }

class HomeScreen extends StatefulWidget {
  final InboxMode mode;
  final AuthState auth;

  const HomeScreen({super.key, required this.mode, required this.auth});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _running = false;

  String get _statusLabel {
    if (widget.mode == InboxMode.demo) {
      return 'Sample inbox';
    }
    return widget.auth.email ?? widget.auth.displayName ?? 'Gmail connected';
  }

  Future<void> _runTriage() async {
    setState(() => _running = true);
    try {
      final EmailSource? source = widget.mode == InboxMode.demo
          ? Services.demoSource
          : Services.gmailSource;
      if (source == null) {
        _showMessage("Gmail source isn't available in this build.");
        return;
      }
      final List<EmailMessage> emails = await source.fetchLast24h();
      final TriageReport report = await Services.analyzer.analyze(emails);
      if (!mounted) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => ResultsScreen(report: report),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showMessage(describeError(error));
    } finally {
      if (mounted) {
        setState(() => _running = false);
      }
    }
  }

  Future<void> _signOut() async {
    await Services.auth.signOut();
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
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
      appBar: AppBar(
        title: const Text('Email Triage'),
        actions: <Widget>[
          if (widget.mode == InboxMode.gmail)
            IconButton(
              onPressed: _signOut,
              icon: const Icon(Icons.logout),
              tooltip: 'Sign out',
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Align(
                alignment: Alignment.centerLeft,
                child: _StatusChip(label: _statusLabel, mode: widget.mode),
              ),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox(
                        width: 260,
                        child: ElevatedButton(
                          onPressed: _running ? null : _runTriage,
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(260, 68),
                            padding: const EdgeInsets.symmetric(
                              vertical: 18,
                              horizontal: 20,
                            ),
                            textStyle: GoogleFonts.lato(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: _running
                              ? const SizedBox(
                                  height: 26,
                                  width: 26,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: MetaColors.onPrimary,
                                  ),
                                )
                              : const Text('Email Triage'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Analyzes your last 24 hours of email',
                        textAlign: TextAlign.center,
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Flat 5px chip naming the inbox currently in play.
class _StatusChip extends StatelessWidget {
  final String label;
  final InboxMode mode;

  const _StatusChip({required this.label, required this.mode});

  @override
  Widget build(BuildContext context) {
    final bool demo = mode == InboxMode.demo;
    return Container(
      decoration: BoxDecoration(
        color: demo ? MetaColors.greyBg : MetaColors.greenBg,
        borderRadius: MetaShape.borderRadius,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            demo ? Icons.inbox_outlined : Icons.mark_email_read_outlined,
            size: 16,
            color: demo ? MetaColors.info : MetaColors.success,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: demo ? MetaColors.info : MetaColors.success,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
