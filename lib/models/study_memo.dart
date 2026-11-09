/// 공부 중 막혔을 때 한 줄로 적어 두는 질문 메모.
/// 막힌 자리에서 오래 붙잡지 않고 적어 둔 뒤 나중에 다시 보도록 돕는다.
class StudyMemo {
  const StudyMemo({
    required this.id,
    required this.text,
    required this.createdAt,
    this.sessionId,
    this.subjectName,
    this.resolved = false,
  });

  final String id;
  final String text;
  final DateTime createdAt;

  /// 적은 세션의 번호. 세션 기록과 이어 볼 때 쓴다.
  final String? sessionId;

  /// 적을 때 고른 과목 이름 (과목이 없으면 null).
  final String? subjectName;

  /// 나중에 풀어서 해결했는지.
  final bool resolved;

  StudyMemo copyWith({bool? resolved}) => StudyMemo(
    id: id,
    text: text,
    createdAt: createdAt,
    sessionId: sessionId,
    subjectName: subjectName,
    resolved: resolved ?? this.resolved,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'createdAt': createdAt.toIso8601String(),
    'sessionId': sessionId,
    'subjectName': subjectName,
    'resolved': resolved,
  };

  factory StudyMemo.fromJson(Map<String, dynamic> json) => StudyMemo(
    id: json['id'] as String,
    text: json['text'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    sessionId: json['sessionId'] as String?,
    subjectName: json['subjectName'] as String?,
    resolved: json['resolved'] as bool? ?? false,
  );
}
