import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/study_store.dart';
import 'ui/app_theme.dart';
import 'ui/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 저장된 기록·설정을 읽은 뒤에 화면을 띄운다.
  final prefs = await SharedPreferences.getInstance();
  runApp(FocusRecoveryApp(store: StudyStore(prefs)));
}

class FocusRecoveryApp extends StatelessWidget {
  const FocusRecoveryApp({super.key, required this.store});

  final StudyStore store;

  @override
  Widget build(BuildContext context) {
    // 설정 화면에서 화면 모양을 바꾸면 바로 반영되도록 저장소를 지켜본다.
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => MaterialApp(
        title: '집중 회복',
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: store.settings.themeMode,
        home: HomeShell(store: store),
      ),
    );
  }
}
