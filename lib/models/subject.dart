/// 공부 과목. 세션을 시작하기 전에 고르고, 기록과 통계에서 과목별로 모아 본다.
class Subject {
  const Subject({required this.id, required this.name, this.colorIndex = 0});

  final String id;
  final String name;

  /// 화면에서 쓸 색의 번호. 실제 색은 UI 쪽에서 정한다.
  final int colorIndex;

  Subject copyWith({String? name, int? colorIndex}) => Subject(
    id: id,
    name: name ?? this.name,
    colorIndex: colorIndex ?? this.colorIndex,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'color': colorIndex,
  };

  factory Subject.fromJson(Map<String, dynamic> json) => Subject(
    id: json['id'] as String,
    name: json['name'] as String,
    colorIndex: (json['color'] as num?)?.toInt() ?? 0,
  );
}
