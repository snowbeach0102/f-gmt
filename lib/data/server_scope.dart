import 'package:flutter/widgets.dart';

import 'server_sync.dart';

/// 설정 화면처럼 따로 열린 화면도 서버 기능을 쓸 수 있게 해 주는 통로.
///
/// 서버 주소와 키를 넣고 빌드했을 때만 `main.dart`가 감싼다. 감싸지 않으면 [maybeOf]가
/// null 이라 서버 관련 화면 요소가 나타나지 않는다.
class ServerScope extends InheritedWidget {
  const ServerScope({super.key, required this.sync, required super.child});

  /// 서버로 보내는 일.
  final ServerSync sync;


  /// 서버 기능이 켜져 있으면 [ServerSync]를, 아니면 null 을 돌려준다.
  static ServerSync? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ServerScope>()?.sync;

  @override
  bool updateShouldNotify(ServerScope oldWidget) => sync != oldWidget.sync;
}
