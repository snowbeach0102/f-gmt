/// 세션 중 사용자가 직접 시작한 휴식 한 번. 이 동안에는 이탈을 감지하지 않는다.
class BreakSpan {
  BreakSpan({required this.startedAt, required this.endedAt});

  final DateTime startedAt;
  final DateTime endedAt;

  Duration get duration => endedAt.difference(startedAt);

  Map<String, dynamic> toJson() => {
    'startedAt': startedAt.toIso8601String(),
    'endedAt': endedAt.toIso8601String(),
  };

  factory BreakSpan.fromJson(Map<String, dynamic> json) => BreakSpan(
    startedAt: DateTime.parse(json['startedAt'] as String),
    endedAt: DateTime.parse(json['endedAt'] as String),
  );
}
