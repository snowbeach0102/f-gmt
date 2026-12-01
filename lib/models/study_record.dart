import '../session/session_summary.dart';
import 'break_span.dart';
import 'distraction_log.dart';

/// 끝난 공부 세션 한 번을 저장한 기록.
class StudyRecord {
  const StudyRecord({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    this.goal,
    this.logs = const [],
    this.breaks = const [],
    this.subjectId,
    this.subjectName,
    this.goalText,
  });

  final String id;
  final DateTime startedAt;
  final DateTime endedAt;
  final Duration? goal;
  final List<DistractionLog> logs;
  final List<BreakSpan> breaks;

  /// 고른 과목. 과목이 지워져도 기록에 이름이 남도록 이름도 함께 저장한다.
  final String? subjectId;
  final String? subjectName;

  /// 시작할 때 적은 "이번에 할 일" 한 줄. 비워 두고 시작했으면 null.
  final String? goalText;

  Duration get elapsed {
    final span = endedAt.difference(startedAt);
    return span.isNegative ? Duration.zero : span;
  }

  Duration get breakTotal =>
      breaks.fold(Duration.zero, (sum, span) => sum + span.duration);

  /// 휴식을 뺀 시간.
  Duration get focusTime {
    final focus = elapsed - breakTotal;
    return focus.isNegative ? Duration.zero : focus;
  }

  bool get goalReached => goal != null && focusTime >= goal!;

  SessionSummary get summary => SessionSummary.from(
    startedAt: startedAt,
    endedAt: endedAt,
    logs: logs,
    breaks: breaks,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'startedAt': startedAt.toIso8601String(),
    'endedAt': endedAt.toIso8601String(),
    'goalSeconds': goal?.inSeconds,
    'logs': [for (final log in logs) log.toJson()],
    'breaks': [for (final span in breaks) span.toJson()],
    'subjectId': subjectId,
    'subjectName': subjectName,
    'goalText': goalText,
  };

  factory StudyRecord.fromJson(Map<String, dynamic> json) {
    final goalSeconds = (json['goalSeconds'] as num?)?.toInt();
    return StudyRecord(
      id: json['id'] as String,
      startedAt: DateTime.parse(json['startedAt'] as String),
      endedAt: DateTime.parse(json['endedAt'] as String),
      goal: goalSeconds == null ? null : Duration(seconds: goalSeconds),
      logs: [
        for (final item in (json['logs'] as List? ?? const []))
          DistractionLog.fromJson(item as Map<String, dynamic>),
      ],
      breaks: [
        for (final item in (json['breaks'] as List? ?? const []))
          BreakSpan.fromJson(item as Map<String, dynamic>),
      ],
      subjectId: json['subjectId'] as String?,
      subjectName: json['subjectName'] as String?,
      goalText: json['goalText'] as String?,
    );
  }
}
