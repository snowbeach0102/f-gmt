import '../core/logical_day.dart';
import '../models/distraction_reason.dart';
import '../models/study_record.dart';
import '../session/session_summary.dart';

/// 통계를 볼 기간. 하루의 기준은 새벽 4시이다(`logicalDate`).
enum StatsRange {
  today(1),
  week(7),
  month(30);

  const StatsRange(this.days);

  /// 오늘을 포함한 날짜 수.
  final int days;
}

/// 하루 동안 집중한 시간.
class DayFocus {
  const DayFocus(this.day, this.focus);

  final DateTime day;
  final Duration focus;
}

/// 과목별 집중 시간. [subjectId]가 null 이면 과목을 고르지 않은 공부.
class SubjectTime {
  const SubjectTime({
    required this.subjectId,
    required this.name,
    required this.focus,
  });

  final String? subjectId;
  final String name;
  final Duration focus;
}

/// 고른 기간의 기록을 모아 계산한 통계.
class StudyStats {
  const StudyStats({
    required this.range,
    required this.sessionCount,
    required this.totalFocus,
    required this.totalBreak,
    required this.previousFocus,
    required this.confirmedCount,
    required this.excludedCount,
    required this.undecidedCount,
    required this.averageAway,
    required this.averageAfterReturn,
    required this.days,
    required this.reasonShares,
    required this.hourBuckets,
    required this.subjects,
  });

  final StatsRange range;
  final int sessionCount;
  final Duration totalFocus;
  final Duration totalBreak;

  /// 바로 앞 같은 길이의 기간에 집중한 시간 (예: 이번 7일 ↔ 그 전 7일).
  final Duration previousFocus;

  final int confirmedCount;
  final int excludedCount;
  final int undecidedCount;

  /// 확정 이탈 전체의 평균 이탈 시간. 확정 이탈이 없으면 null.
  final Duration? averageAway;

  /// 세션마다 구한 "복귀 후 평균 집중 구간"의 평균. 해당 세션이 없으면 null.
  final Duration? averageAfterReturn;

  /// 오래된 날부터 오늘까지, 기록이 없는 날은 0으로 채운 하루별 집중 시간.
  final List<DayFocus> days;

  /// 확정 이탈의 이유별 건수와 비율 (많은 순).
  final List<ReasonShare> reasonShares;

  /// 확정 이탈을 4시간 단위로 센 것. 0번은 0~4시, 5번은 20~24시.
  final List<int> hourBuckets;

  /// 집중 시간이 긴 과목부터.
  final List<SubjectTime> subjects;

  bool get isEmpty => sessionCount == 0;

  /// 확정 이탈이 가장 많았던 4시간 구간의 번호. 이탈이 없으면 null.
  int? get peakBucket {
    var best = -1;
    var bestCount = 0;
    for (var i = 0; i < hourBuckets.length; i++) {
      if (hourBuckets[i] > bestCount) {
        best = i;
        bestCount = hourBuckets[i];
      }
    }
    return best < 0 ? null : best;
  }
}

DateTime _addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// [records]에서 [range] 기간의 통계를 계산한다. 기준 시각 [now]는 테스트에서 바꿀 수 있다.
///
/// 확정 이탈만 이탈 횟수·평균에 넣고, 제외·미확정은 따로 센다.
StudyStats computeStats(
  List<StudyRecord> records,
  StatsRange range, {
  required DateTime now,
  String? Function(StudyRecord record)? subjectNameOf,
}) {
  final today = logicalDate(now);
  final first = _addDays(today, -(range.days - 1));
  final previousFirst = _addDays(first, -range.days);

  final inRange = <StudyRecord>[];
  var previousFocus = Duration.zero;
  for (final record in records) {
    final day = logicalDate(record.startedAt);
    if (!day.isBefore(first) && !day.isAfter(today)) {
      inRange.add(record);
    } else if (!day.isBefore(previousFirst) && day.isBefore(first)) {
      previousFocus += record.focusTime;
    }
  }

  var totalFocus = Duration.zero;
  var totalBreak = Duration.zero;
  var excluded = 0;
  var undecided = 0;
  var confirmedAway = Duration.zero;
  final reasonCounts = <DistractionReason, int>{};
  final buckets = List<int>.filled(6, 0);
  final perDay = <DateTime, Duration>{};
  final perSubject = <String, Duration>{};
  final subjectNames = <String, String>{};
  final afterReturn = <Duration>[];
  var confirmedCount = 0;

  for (final record in inRange) {
    totalFocus += record.focusTime;
    totalBreak += record.breakTotal;
    final day = logicalDate(record.startedAt);
    perDay.update(
      day,
      (value) => value + record.focusTime,
      ifAbsent: () => record.focusTime,
    );

    final key = record.subjectId ?? '';
    perSubject.update(
      key,
      (value) => value + record.focusTime,
      ifAbsent: () => record.focusTime,
    );
    subjectNames[key] ??=
        (subjectNameOf != null ? subjectNameOf(record) : record.subjectName) ??
        '과목 없음';

    for (final log in record.logs) {
      switch (log.reason.category) {
        case ReasonCategory.confirmed:
          confirmedCount++;
          confirmedAway += log.duration ?? Duration.zero;
          reasonCounts.update(log.reason, (v) => v + 1, ifAbsent: () => 1);
          buckets[log.leftAt.hour ~/ 4]++;
        case ReasonCategory.excluded:
          excluded++;
        case ReasonCategory.undecided:
          undecided++;
      }
    }

    final average = record.summary.afterReturnAverage;
    if (average != null) afterReturn.add(average);
  }

  final shares = [
    for (final entry in reasonCounts.entries)
      ReasonShare(
        reason: entry.key,
        count: entry.value,
        share: entry.value / confirmedCount,
      ),
  ]..sort((a, b) => b.count.compareTo(a.count));

  final subjects = [
    for (final entry in perSubject.entries)
      SubjectTime(
        subjectId: entry.key.isEmpty ? null : entry.key,
        name: subjectNames[entry.key] ?? '과목 없음',
        focus: entry.value,
      ),
  ]..sort((a, b) => b.focus.compareTo(a.focus));

  return StudyStats(
    range: range,
    sessionCount: inRange.length,
    totalFocus: totalFocus,
    totalBreak: totalBreak,
    previousFocus: previousFocus,
    confirmedCount: confirmedCount,
    excludedCount: excluded,
    undecidedCount: undecided,
    averageAway: confirmedCount == 0 ? null : confirmedAway ~/ confirmedCount,
    averageAfterReturn: afterReturn.isEmpty
        ? null
        : afterReturn.fold(Duration.zero, (sum, d) => sum + d) ~/
              afterReturn.length,
    days: [
      for (var i = 0; i < range.days; i++)
        DayFocus(
          _addDays(first, i),
          perDay[_addDays(first, i)] ?? Duration.zero,
        ),
    ],
    reasonShares: shares,
    hourBuckets: buckets,
    subjects: subjects,
  );
}

/// 4시간 구간 번호를 "20~24시" 같은 글자로 바꾼다.
String bucketLabel(int bucket) => '${bucket * 4}~${bucket * 4 + 4}시';

/// 통계에서 읽어 낸 사실을 짧은 문장으로 돌려준다. 원인을 단정하지 않고 관찰한 것만 말한다.
///
/// 확정 이탈이 3번 미만이면 우연일 수 있어 문장을 만들지 않는다.
List<String> insightsFor(StudyStats stats) {
  if (stats.confirmedCount < 3) return const [];
  final lines = <String>[];
  final top = stats.reasonShares.isEmpty ? null : stats.reasonShares.first;
  if (top != null) {
    // 문장 끝이 "…예요."로 한 글자만 다음 줄에 떨어지지 않게 이름: 값 꼴로 적는다.
    lines.add(
      '가장 많았던 이탈 이유: ${top.reason.label} (${(top.share * 100).round()}%)',
    );
  }
  final peak = stats.peakBucket;
  if (peak != null) {
    lines.add('이탈이 가장 많았던 시간대: ${bucketLabel(peak)}');
  }
  return lines;
}
