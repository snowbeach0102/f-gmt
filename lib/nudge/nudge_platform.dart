import 'package:flutter/services.dart';

/// 공부 중 알림과 질문 알림을 기기에 띄우는 일. 안드로이드 쪽(`MainActivity.kt`)이 한다.
///
/// 규칙은 [NudgeScheduler] 가 정하고, 이 인터페이스는 실제로 띄우는 일만 맡는다.
/// 테스트에서는 가짜 구현을 넣는다.
abstract class NudgePlatform {
  /// 알림 권한을 요청한다. 이미 허용됐거나 요청이 필요 없는 안드로이드 버전이면 바로 true.
  Future<bool> requestPermission();

  /// 공부 중에 앱이 멈추지 않도록 "공부 중" 알림을 띄우는 포그라운드 서비스를 시작한다.
  Future<void> startService({required String title, required String body});

  Future<void> stopService();

  /// 질문 알림을 띄운다. 이미 떠 있으면 내용을 바꾼다.
  Future<void> show({required String title, required String body});

  /// 떠 있는 질문 알림을 지운다.
  Future<void> cancel();

  /// '다른 앱 위에 표시' 권한이 허용돼 있는지. 복귀 미션이 앱을 앞으로 끌어오려면 필요하다.
  Future<bool> hasOverlayPermission();

  /// 이 앱의 '다른 앱 위에 표시' 설정 화면을 연다. 허용은 사용자가 직접 한다.
  Future<void> openOverlaySettings();

  /// 다른 앱을 쓰고 있을 때 이 앱을 앞으로 끌어온다. 권한이 없으면 안드로이드가 막을 수 있다.
  Future<void> bringToFront();
}

/// 안드로이드의 `MethodChannel('f_gmt/nudge')` 로 [NudgePlatform] 을 구현한다.
///
/// 안드로이드가 아니거나 알림을 띄우지 못해도 앱이 멈추지 않도록 오류는 삼킨다.
class AndroidNudgePlatform implements NudgePlatform {
  const AndroidNudgePlatform();

  static const _channel = MethodChannel('f_gmt/nudge');

  Future<T?> _call<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> requestPermission() async =>
      await _call<bool>('requestPermission') ?? false;

  @override
  Future<void> startService({required String title, required String body}) =>
      _call<void>('startService', {'title': title, 'body': body});

  @override
  Future<void> stopService() => _call<void>('stopService');

  @override
  Future<void> show({required String title, required String body}) =>
      _call<void>('show', {'title': title, 'body': body});

  @override
  Future<void> cancel() => _call<void>('cancel');

  @override
  Future<bool> hasOverlayPermission() async =>
      await _call<bool>('hasOverlayPermission') ?? false;

  @override
  Future<void> openOverlaySettings() => _call<void>('openOverlaySettings');

  @override
  Future<void> bringToFront() => _call<void>('bringToFront');
}
