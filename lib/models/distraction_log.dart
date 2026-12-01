import 'distraction_reason.dart';

/// 앱을 떠난 지 이 시간이 되면 복귀 미션(또는 질문 알림)이 시작된다.
/// 알림 규칙([NudgeScheduler])과 통계(3분 이상 이탈끼리 비교)가 같은 값을 쓴다.
const Duration missionAfter = Duration(minutes: 3);

/// 한 번의 이탈에서 복귀 미션이 어떻게 끝났는지.
enum MissionOutcome {
  /// 이번에 할 일을 따라 쓰고 돌아왔다.
  done,

  /// 미션이 시작됐지만 건너뛰었거나, 마치기 전에 닫혔다(화면 꺼짐 등).
  skipped,

  /// 미션이 시작되지 않았다(알림만·권한 없음·이번에 할 일 없음·3분 전에 돌아옴).
  none,
}

/// 앱을 벗어났다 돌아온 한 번의 기록. 사유는 복귀 후 정해지며 그 전에는 미선택이다.
class DistractionLog {
  DistractionLog({required this.leftAt, this.returnedAt});

  final DateTime leftAt;
  DateTime? returnedAt;
  DistractionReason reason = DistractionReason.unselected;

  /// 복귀 미션(이번에 할 일 따라 쓰기)을 마치고 돌아왔는지. 건너뛰었거나 미션이 없었으면 false.
  bool missionDone = false;

  /// 복귀 미션이 시작됐는지. 마쳤든 건너뛰었든 시작됐으면 true, 미션 없이 끝난 이탈은 false.
  /// 이 항목이 생기기 전의 기록에는 없어서, 미션을 마친 기록만 true 로 읽는다.
  bool missionShown = false;

  /// 이 이탈에서 미션이 어떻게 끝났는지. 통계에서 "함 / 건너뜀 / 안 떴음"으로 나눌 때 쓴다.
  MissionOutcome get missionOutcome {
    if (missionDone) return MissionOutcome.done;
    if (missionShown) return MissionOutcome.skipped;
    return MissionOutcome.none;
  }

  /// 복귀 시각(resumed) 기준 이탈 시간. 복귀 전에는 null.
  Duration? get duration => returnedAt?.difference(leftAt);

  Map<String, dynamic> toJson() => {
    'leftAt': leftAt.toIso8601String(),
    'returnedAt': returnedAt?.toIso8601String(),
    'reason': reason.code,
    'missionDone': missionDone,
    'missionShown': missionShown,
  };

  factory DistractionLog.fromJson(Map<String, dynamic> json) {
    final returned = json['returnedAt'] as String?;
    final done = json['missionDone'] as bool? ?? false;
    return DistractionLog(
        leftAt: DateTime.parse(json['leftAt'] as String),
        returnedAt: returned == null ? null : DateTime.parse(returned),
      )
      ..reason = DistractionReason.fromCode(json['reason'] as String?)
      ..missionDone = done
      // 옛 기록에는 missionShown 이 없다. 미션을 마친 기록은 미션이 떴던 것이니 true 로 읽는다.
      ..missionShown = json['missionShown'] as bool? ?? done;
  }
}
