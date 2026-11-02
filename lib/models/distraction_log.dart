import 'distraction_reason.dart';

/// 앱을 벗어났다 돌아온 한 번의 기록. 사유는 복귀 후 정해지며 그 전에는 미선택이다.
class DistractionLog {
  DistractionLog({required this.leftAt});

  final DateTime leftAt;
  DateTime? returnedAt;
  DistractionReason reason = DistractionReason.unselected;

  /// 복귀 시각(resumed) 기준 이탈 시간. 복귀 전에는 null.
  Duration? get duration => returnedAt?.difference(leftAt);
}
