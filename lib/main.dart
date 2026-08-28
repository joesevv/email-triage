import 'package:flutter/material.dart';

import 'screens/connect_screen.dart';
import 'theme.dart';

void main() {
  runApp(const EmailTriageApp());
}

class EmailTriageApp extends StatelessWidget {
  const EmailTriageApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Email Triage',
      debugShowCheckedModeBanner: false,
      theme: buildMetaTheme(),
      home: const ConnectScreen(),
    );
  }
}
