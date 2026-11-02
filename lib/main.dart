import 'package:flutter/material.dart';

import 'ui/focus_timer_page.dart';

void main() {
  runApp(const FocusRecoveryApp());
}

class FocusRecoveryApp extends StatelessWidget {
  const FocusRecoveryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '집중 회복',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const FocusTimerPage(),
    );
  }
}
