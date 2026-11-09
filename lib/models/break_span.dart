/// 세션 중 사용자가 직접 시작한 휴식 한 번. 이 동안에는 이탈을 감지하지 않는다.
class BreakSpan {
  BreakSpan({required this.startedAt, required this.endedAt});

  final DateTime startedAt;
  final DateTime endedAt;

  Duration get duration => endedAt.difference(startedAt);
}
