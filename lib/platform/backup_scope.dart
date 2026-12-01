import 'package:flutter/widgets.dart';

import 'backup_platform.dart';

/// 설정 화면처럼 따로 열린 화면도 백업 기능을 쓸 수 있게 해 주는 통로.
///
/// 앱 맨 위(`main.dart`)에서만 감싼다. 감싸지 않은 곳(테스트)에서는 [maybeOf] 가 null 이라
/// 설정 화면에 내보내기·불러오기 버튼이 나타나지 않는다.
class BackupScope extends InheritedWidget {
  const BackupScope({super.key, required this.platform, required super.child});

  final BackupPlatform platform;

  static BackupPlatform? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BackupScope>()?.platform;

  @override
  bool updateShouldNotify(BackupScope oldWidget) =>
      platform != oldWidget.platform;
}
