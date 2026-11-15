import 'distraction_reason.dart';

/// 앱을 벗어났다 돌아온 한 번의 기록. 사유는 복귀 후 정해지며 그 전에는 미선택이다.
class DistractionLog {
  DistractionLog({required this.leftAt, this.returnedAt});

  final DateTime leftAt;
  DateTime? returnedAt;
  DistractionReason reason = DistractionReason.unselected;

  /// 복귀 미션(이번에 할 일 따라 쓰기)을 마치고 돌아왔는지. 건너뛰었거나 미션이 없었으면 false.
  bool missionDone = false;

  /// 복귀 시각(resumed) 기준 이탈 시간. 복귀 전에는 null.
  Duration? get duration => returnedAt?.difference(leftAt);

  Map<String, dynamic> toJson() => {
    'leftAt': leftAt.toIso8601String(),
    'returnedAt': returnedAt?.toIso8601String(),
    'reason': reason.code,
    'missionDone': missionDone,
  };

  factory DistractionLog.fromJson(Map<String, dynamic> json) {
    final returned = json['returnedAt'] as String?;
    return DistractionLog(
      leftAt: DateTime.parse(json['leftAt'] as String),
      returnedAt: returned == null ? null : DateTime.parse(returned),
    )
      ..reason = DistractionReason.fromCode(json['reason'] as String?)
      ..missionDone = json['missionDone'] as bool? ?? false;
  }
}
