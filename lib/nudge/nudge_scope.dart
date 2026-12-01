import 'package:flutter/widgets.dart';

import 'nudge_platform.dart';

/// 앱 어디서든(설정 화면처럼 따로 열린 화면 포함) 알림·권한 기능을 쓸 수 있게 해 주는 통로.
///
/// 앱 맨 위(`main.dart`)에서만 감싼다. 감싸지 않은 곳(테스트)에서는 [maybeOf] 가 null 이라
/// 권한을 확인하는 화면 요소가 나타나지 않는다.
class NudgeScope extends InheritedWidget {
  const NudgeScope({super.key, required this.platform, required super.child});

  final NudgePlatform platform;

  static NudgePlatform? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NudgeScope>()?.platform;

  @override
  bool updateShouldNotify(NudgeScope oldWidget) =>
      platform != oldWidget.platform;
}
