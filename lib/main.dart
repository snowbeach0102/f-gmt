import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/study_store.dart';
import 'nudge/nudge_platform.dart';
import 'nudge/nudge_scheduler.dart';
import 'nudge/nudge_scope.dart';
import 'platform/backup_platform.dart';
import 'platform/backup_scope.dart';
import 'platform/screen_events.dart';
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

  /// 화면 꺼짐·켜짐·잠금 해제 신호. 여러 번 만들어지지 않도록 한 번만 받는다.
  static final Stream<ScreenEvent> _screenEvents = ScreenEvents.stream
      .asBroadcastStream();

  /// 이탈이 길어질 때 질문 알림을 보내는 규칙. 앱 전체에서 하나만 둔다.
  static const NudgePlatform _platform = AndroidNudgePlatform();
  static final NudgeScheduler _nudge = NudgeScheduler(platform: _platform);

  /// 백업 파일 저장·불러오기. 설정 화면의 "데이터" 칸에서 쓴다.
  static const BackupPlatform _backup = FilePickerBackupPlatform();

  @override
  Widget build(BuildContext context) {
    // 설정 화면에서 화면 모양을 바꾸면 바로 반영되도록 저장소를 지켜본다.
    // 설정 화면이 권한을 확인할 수 있게 알림 통로(NudgeScope)를 맨 위에 둔다.
    // 백업 파일을 폰의 파일 창으로 내보내고 가져오는 통로(BackupScope)도 같은 자리에 둔다.
    return NudgeScope(
      platform: _platform,
      child: BackupScope(
        platform: _backup,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => MaterialApp(
            title: '집중 회복',
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: store.settings.themeMode,
            home: HomeShell(
              store: store,
              screenEvents: _screenEvents,
              nudge: _nudge,
            ),
          ),
        ),
      ),
    );
  }
}
