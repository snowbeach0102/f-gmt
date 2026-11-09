import 'package:flutter/material.dart';

import 'ui/app_theme.dart';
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
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      // 폰의 라이트·다크 설정을 따른다.
      themeMode: ThemeMode.system,
      home: const FocusTimerPage(),
    );
  }
}
