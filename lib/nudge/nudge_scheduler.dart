// 공개 이름은 `platform`이어야 해서(비공개 이름은 호출하는 쪽에서 쓸 수 없다) 생성자에서 직접 옮긴다.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import '../models/distraction_log.dart';
import '../models/nudge_level.dart';
import '../session/focus_session.dart';
import 'nudge_platform.dart';

typedef TimerFactory = Timer Function(Duration delay, void Function() callback);

/// 이탈이 길어질 때 알려 주고 돌아오게 하는 규칙.
///
/// - 공부 중에는 "공부 중" 알림(포그라운드 서비스)을 띄워 앱이 멈추지 않게 한다.
///   앱이 멈추면 화면이 꺼진 뒤의 신호와 이 타이머가 제때 오지 않는다.
/// - 앱을 떠난 지 **3분**이 되면
///   - "알림+미션"이고, 이번에 할 일이 있고, '다른 앱 위에 표시' 권한이 있으면
///     복귀 미션을 시작하고 앱을 앞으로 끌어온다(질문 알림은 보내지 않는다).
///   - 그 밖에는 질문 알림을 보낸다.
/// - **10분**이 되면 돌아오지 않았을 때 질문 알림을 한 번 더 보낸다.
/// - 돌아오거나, 휴식을 시작하거나, 세션이 끝나거나, 강도를 끄면 알림을 취소한다.
/// - `inactive`만으로는 이탈이 아니므로(세션이 이탈로 열어야 한다) 알림도 없다.
///
/// 세션은 순수하게 두고, 화면이 세션이 바뀔 때마다 [sync] 를 부른다.
class NudgeScheduler {
  NudgeScheduler({
    required NudgePlatform platform,
    Now? now,
    TimerFactory? timer,
  }) : _platform = platform,
       _now = now ?? DateTime.now,
       _timer = timer ?? Timer.new;

  /// 앱을 떠난 뒤 알리는 시점. 첫 번째(3분)에 미션이 올 수 있다.
  static const delays = [missionAfter, Duration(minutes: 10)];

  final NudgePlatform _platform;
  final Now _now;
  final TimerFactory _timer;

  /// 3분이 되었을 때 복귀 미션을 시작하는 일. 화면이 정해서 넣는다(세션의 `beginMission`).
  /// 미션을 시작했으면 true, 지금은 할 수 없으면 false 를 돌려준다.
  bool Function()? onMission;

  final List<Timer> _timers = [];
  bool _serviceOn = false;
  bool _permissionAsked = false;

  /// 지금 알림을 예약해 둔 이탈의 (떠난 시각, 강도). 예약이 없으면 null.
  ({DateTime away, NudgeLevel level})? _scheduled;

  /// 공부 중에 띄워 두는 알림의 문구.
  static const serviceTitle = '공부 중';
  static const serviceBody = '앱을 떠났다 돌아오는 시간을 재고 있어요.';

  /// [index] 번째(0부터) 질문 알림의 제목과 내용. 비난하지 않고 묻는다.
  static ({String title, String body}) message(int index, String? goalText) {
    final goal = goalText == null ? null : '이번에 할 일: $goalText';
    if (index == 0) {
      return (title: '지금 하는 게 계획에 있던 건가요?', body: goal ?? '공부하던 중이었어요. 준비되면 돌아와요.');
    }
    const ask = '지금 할 첫 한 가지만 정해 볼까요?';
    return (title: '아직 돌아오지 않았어요', body: goal == null ? ask : '$goal\n$ask');
  }

  /// 세션과 설정이 바뀔 때마다 부른다. 필요한 알림을 예약하거나 거둔다.
  void sync({required FocusSession session, required NudgeLevel level}) {
    final wanted = level != NudgeLevel.off && session.isRunning;
    if (wanted) {
      _startService();
    } else {
      _stopService();
    }

    final awaySince = (wanted && !session.isOnBreak) ? session.awaySince : null;
    final next = awaySince == null ? null : (away: awaySince, level: level);
    if (next == _scheduled) return;
    _clearNudges();
    _scheduled = next;
    if (next == null) return;

    final goalText = session.goalText;
    for (var i = 0; i < delays.length; i++) {
      final wait = next.away.add(delays[i]).difference(_now());
      _timers.add(
        _timer(
          wait.isNegative ? Duration.zero : wait,
          () => unawaited(_fire(i, next, goalText)),
        ),
      );
    }
  }

  /// [index] 번째 알림 시각이 되었을 때 한다.
  Future<void> _fire(
    int index,
    ({DateTime away, NudgeLevel level}) scheduled,
    String? goalText,
  ) async {
    // 3분에 미션: 미션 강도이고, 이번에 할 일이 있고, 권한이 있을 때만.
    if (index == 0 &&
        scheduled.level == NudgeLevel.notifyMission &&
        goalText != null &&
        onMission != null) {
      final granted = await _platform.hasOverlayPermission();
      // 권한을 확인하는 사이에 돌아왔거나 상태가 바뀌었다면 아무것도 하지 않는다.
      if (_scheduled != scheduled) return;
      if (granted) {
        // 세션이 먼저 미션을 기다리는 상태가 되어야, 앱이 앞으로 와도 이탈이 닫히지 않는다.
        if (onMission!()) await _platform.bringToFront();
        return;
      }
    }
    final text = message(index, goalText);
    await _platform.show(title: text.title, body: text.body);
  }

  void _startService() {
    if (_serviceOn) return;
    _serviceOn = true;
    unawaited(() async {
      await _platform.startService(title: serviceTitle, body: serviceBody);
      // 권한 창은 한 번만 띄운다. 거절해도 알림만 안 보일 뿐 나머지는 그대로 동작한다.
      if (!_permissionAsked) {
        _permissionAsked = true;
        await _platform.requestPermission();
      }
    }());
  }

  void _stopService() {
    if (!_serviceOn) return;
    _serviceOn = false;
    unawaited(_platform.stopService());
  }

  void _clearNudges() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    if (_scheduled != null) unawaited(_platform.cancel());
  }

  /// 화면이 사라질 때 정리한다.
  void dispose() {
    _clearNudges();
    _scheduled = null;
    _stopService();
  }
}
