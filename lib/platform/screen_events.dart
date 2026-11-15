import 'package:flutter/services.dart';

/// 기기 화면에서 일어난 일. 안드로이드 쪽(`MainActivity.kt`)이 알려 준다.
enum ScreenEvent {
  /// 화면이 꺼졌다.
  off,

  /// 화면이 켜졌다. 아직 잠금 화면일 수 있다.
  on,

  /// 잠금이 풀렸다.
  present,
}

/// 화면 꺼짐·켜짐·잠금 해제 신호.
///
/// Flutter 의 앱 생명주기로는 "앱을 떠난 것"과 "화면이 꺼진 것"이 똑같이 `paused` 로
/// 보여서 구분할 수 없다. 그래서 안드로이드에서 따로 받는다. 안드로이드가 아닌 곳에서는
/// 신호가 오지 않을 뿐 오류가 나지 않는다.
class ScreenEvents {
  const ScreenEvents._();

  static const _channel = EventChannel('f_gmt/screen_events');

  static Stream<ScreenEvent> get stream => _channel
      .receiveBroadcastStream()
      .map(parse)
      .where((event) => event != null)
      .cast<ScreenEvent>();

  /// 안드로이드가 보낸 글자를 [ScreenEvent] 로 바꾼다. 모르는 글자는 null.
  static ScreenEvent? parse(Object? raw) => switch (raw) {
    'off' => ScreenEvent.off,
    'on' => ScreenEvent.on,
    'present' => ScreenEvent.present,
    _ => null,
  };
}
