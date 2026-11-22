import '../core/format.dart';
import '../core/logical_day.dart';
import '../models/distraction_log.dart';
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

/// 복귀 미션 결과별로 모은 이탈 묶음 하나.
///
/// 확정 이탈 중 [missionAfter](3분) 이상 이탈만 센다. 미션은 3분에 시작하므로 그보다 짧은 이탈은
/// 미션이 나올 수 없어서 비교에 넣으면 "미션 없는 쪽"이 부풀려진다.
class MissionGroup {
  const MissionGroup({
    required this.outcome,
    required this.count,
    required this.averageAway,
    required this.afterReturnCount,
    required this.averageAfterReturn,
  });

  final MissionOutcome outcome;
  final int count;

  /// 이 묶음 이탈의 평균 이탈 시간. 이탈이 없으면 null.
  /// 미션은 마친 순간 이탈이 끝나므로 미션 쪽이 짧게 나오는 것은 자연스럽다.
  final Duration? averageAway;

  /// "복귀 후 집중 구간"을 잴 수 있었던 이탈 수. 세션 마지막 이탈은 종료로 끊겨서 뺀다.
  final int afterReturnCount;

  /// 이 묶음 이탈에서 돌아온 뒤 다음 이탈까지 이어진 집중 구간의 평균. 잴 수 있는 것이 없으면 null.
  final Duration? averageAfterReturn;
}

/// 3분 이상 이탈을 복귀 미션 결과(함 / 건너뜀 / 안 떴음)로 나눈 비교.
class MissionComparison {
  const MissionComparison(this.groups);

  /// [MissionOutcome] 순서(함, 건너뜀, 안 떴음)로 항상 세 묶음이 들어 있다.
  final List<MissionGroup> groups;

  MissionGroup of(MissionOutcome outcome) =>
      groups.firstWhere((group) => group.outcome == outcome);

  /// 3분 이상 확정 이탈의 수.
  int get eligibleCount => groups.fold(0, (sum, group) => sum + group.count);

  /// 미션이 시작된 이탈의 수(마침 + 건너뜀).
  int get shownCount =>
      of(MissionOutcome.done).count + of(MissionOutcome.skipped).count;

  /// 미션이 한 번이라도 시작됐으면 true. 이때만 통계에 비교를 보여 준다.
  bool get hasMission => shownCount > 0;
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
    required this.mission,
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

  /// 3분 이상 확정 이탈을 복귀 미션 결과로 나눈 비교.
  final MissionComparison mission;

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
  final missionAcc = {
    for (final outcome in MissionOutcome.values) outcome: _MissionAcc(),
  };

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

    final summary = record.summary;
    for (final log in record.logs) {
      switch (log.reason.category) {
        case ReasonCategory.confirmed:
          confirmedCount++;
          confirmedAway += log.duration ?? Duration.zero;
          reasonCounts.update(log.reason, (v) => v + 1, ifAbsent: () => 1);
          buckets[log.leftAt.hour ~/ 4]++;
          final away = log.duration;
          if (away != null && away >= missionAfter) {
            missionAcc[log.missionOutcome]!.add(
              away,
              summary.afterReturnByLog[log],
            );
          }
        case ReasonCategory.excluded:
          excluded++;
        case ReasonCategory.undecided:
          undecided++;
      }
    }

    final average = summary.afterReturnAverage;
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
    mission: MissionComparison([
      for (final outcome in MissionOutcome.values)
        missionAcc[outcome]!.toGroup(outcome),
    ]),
  );
}

/// [computeStats] 가 복귀 미션 결과별로 이탈을 모으는 그릇.
class _MissionAcc {
  int count = 0;
  Duration away = Duration.zero;
  final List<Duration> afterReturn = [];

  void add(Duration awayTime, Duration? stretchAfter) {
    count++;
    away += awayTime;
    if (stretchAfter != null) afterReturn.add(stretchAfter);
  }

  MissionGroup toGroup(MissionOutcome outcome) => MissionGroup(
    outcome: outcome,
    count: count,
    averageAway: count == 0 ? null : away ~/ count,
    afterReturnCount: afterReturn.length,
    averageAfterReturn: afterReturn.isEmpty
        ? null
        : afterReturn.fold(Duration.zero, (sum, d) => sum + d) ~/
              afterReturn.length,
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

/// 복귀 미션을 마친 이탈과 미션이 없던 이탈의 "복귀 후 집중 구간"을 견준 한 줄. 관찰만 적고 원인은 단정하지 않는다.
///
/// 두 묶음 모두 잴 수 있는 이탈이 3건 이상일 때만 만든다(적으면 우연일 수 있다). 차이가 1분
/// 미만이면 비슷하다고 적는다. 건너뜀 묶음은 이 문장에 쓰지 않는다.
String? missionObservation(MissionComparison mission) {
  final done = mission.of(MissionOutcome.done);
  final none = mission.of(MissionOutcome.none);
  if (done.afterReturnCount < 3 || none.afterReturnCount < 3) return null;
  final diff = done.averageAfterReturn! - none.averageAfterReturn!;
  if (diff.abs() < const Duration(minutes: 1)) {
    return '복귀 후 집중 구간: 미션을 마친 쪽과 미션이 없던 쪽이 비슷했어요';
  }
  final more = diff.isNegative ? '짧았어요' : '길었어요';
  return '복귀 후 집중 구간: 미션을 마친 쪽이 ${formatSpan(diff.abs())} 더 $more';
}
