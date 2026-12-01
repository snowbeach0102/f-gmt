import 'package:flutter_test/flutter_test.dart';
import 'package:f_gmt_main/models/break_span.dart';
import 'package:f_gmt_main/models/distraction_log.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/models/study_record.dart';
import 'package:f_gmt_main/stats/stats_calculator.dart';

/// 2026-11-09(월) 22:00 — 논리적 하루로도 11월 9일이다.
final _now = DateTime(2026, 11, 9, 22);

DistractionLog _log(
  DateTime leftAt,
  int awayMinutes,
  DistractionReason reason,
) => DistractionLog(
  leftAt: leftAt,
  returnedAt: leftAt.add(Duration(minutes: awayMinutes)),
)..reason = reason;

StudyRecord _record(
  String id,
  DateTime start,
  int minutes, {
  List<DistractionLog> logs = const [],
  int breakMinutes = 0,
  String? subjectId,
  String? subjectName,
}) {
  return StudyRecord(
    id: id,
    startedAt: start,
    endedAt: start.add(Duration(minutes: minutes)),
    logs: logs,
    breaks: breakMinutes == 0
        ? const []
        : [
            BreakSpan(
              startedAt: start.add(const Duration(minutes: 1)),
              endedAt: start.add(Duration(minutes: 1 + breakMinutes)),
            ),
          ],
    subjectId: subjectId,
    subjectName: subjectName,
  );
}

void main() {
  test('기록이 없으면 비어 있고 평균은 null 이다', () {
    final stats = computeStats(const [], StatsRange.week, now: _now);

    expect(stats.isEmpty, isTrue);
    expect(stats.totalFocus, Duration.zero);
    expect(stats.averageAway, isNull);
    expect(stats.averageAfterReturn, isNull);
    expect(stats.peakBucket, isNull);
    expect(stats.reasonShares, isEmpty);
    expect(insightsFor(stats), isEmpty);
    expect(stats.days, hasLength(7));
    expect(stats.days.every((d) => d.focus == Duration.zero), isTrue);
  });

  test('오늘 보기는 논리적 하루(새벽 4시 기준)로 모은다', () {
    final records = [
      _record('a', DateTime(2026, 11, 9, 19), 60),
      // 11월 10일 새벽 2시는 아직 11월 9일 밤으로 본다.
      _record('b', DateTime(2026, 11, 10, 2), 30),
      // 11월 9일 새벽 1시는 11월 8일 밤이라 오늘이 아니다.
      _record('c', DateTime(2026, 11, 9, 1), 45),
    ];
    final stats = computeStats(
      records,
      StatsRange.today,
      now: DateTime(2026, 11, 10, 2, 40),
    );

    expect(stats.sessionCount, 2);
    expect(stats.totalFocus, const Duration(minutes: 90));
    expect(stats.previousFocus, const Duration(minutes: 45));
    expect(stats.days, hasLength(1));
  });

  test('집중 시간은 휴식을 뺀 값이고 일주일 막대는 날짜별로 채운다', () {
    final records = [
      _record('a', DateTime(2026, 11, 9, 20), 60, breakMinutes: 10),
      _record('b', DateTime(2026, 11, 7, 20), 30),
      _record('c', DateTime(2026, 11, 7, 22), 20),
    ];
    final stats = computeStats(records, StatsRange.week, now: _now);

    expect(stats.sessionCount, 3);
    expect(stats.totalFocus, const Duration(minutes: 100));
    expect(stats.totalBreak, const Duration(minutes: 10));
    expect(stats.days.first.day, DateTime(2026, 11, 3));
    expect(stats.days.last.day, DateTime(2026, 11, 9));
    expect(stats.days.last.focus, const Duration(minutes: 50));
    expect(
      stats.days.firstWhere((d) => d.day == DateTime(2026, 11, 7)).focus,
      const Duration(minutes: 50),
    );
    expect(
      stats.days.firstWhere((d) => d.day == DateTime(2026, 11, 5)).focus,
      Duration.zero,
    );
  });

  test('기간 밖 기록은 빠지고 바로 앞 기간은 비교용으로만 센다', () {
    final records = [
      _record('now', DateTime(2026, 11, 8, 20), 40),
      _record('prev', DateTime(2026, 11, 1, 20), 25),
      _record('older', DateTime(2026, 10, 20, 20), 99),
    ];
    final stats = computeStats(records, StatsRange.week, now: _now);

    expect(stats.sessionCount, 1);
    expect(stats.totalFocus, const Duration(minutes: 40));
    expect(stats.previousFocus, const Duration(minutes: 25));
  });

  test('확정 이탈만 횟수·평균·이유 비율에 넣고 제외·미확정은 따로 센다', () {
    final start = DateTime(2026, 11, 9, 20);
    final record = _record(
      'a',
      start,
      60,
      logs: [
        _log(
          start.add(const Duration(minutes: 5)),
          2,
          DistractionReason.shortForm,
        ),
        _log(
          start.add(const Duration(minutes: 15)),
          4,
          DistractionReason.shortForm,
        ),
        _log(
          start.add(const Duration(minutes: 30)),
          6,
          DistractionReason.messenger,
        ),
        _log(
          start.add(const Duration(minutes: 40)),
          9,
          DistractionReason.studyApp,
        ),
        _log(
          start.add(const Duration(minutes: 50)),
          1,
          DistractionReason.unselected,
        ),
      ],
    );
    final stats = computeStats([record], StatsRange.today, now: _now);

    expect(stats.confirmedCount, 3);
    expect(stats.excludedCount, 1);
    expect(stats.undecidedCount, 1);
    expect(stats.averageAway, const Duration(minutes: 4));
    expect(stats.reasonShares.first.reason, DistractionReason.shortForm);
    expect(stats.reasonShares.first.count, 2);
    expect(stats.reasonShares.first.share, closeTo(2 / 3, 0.001));
    expect(stats.reasonShares.last.reason, DistractionReason.messenger);
  });

  test('확정 이탈은 시작 시각의 4시간 구간으로 센다', () {
    final records = [
      _record(
        'a',
        DateTime(2026, 11, 9, 20),
        60,
        logs: [
          _log(DateTime(2026, 11, 9, 20, 5), 1, DistractionReason.shortForm),
          _log(DateTime(2026, 11, 9, 20, 30), 1, DistractionReason.messenger),
          _log(DateTime(2026, 11, 9, 23, 59), 1, DistractionReason.shortForm),
        ],
      ),
    ];
    final stats = computeStats(records, StatsRange.today, now: _now);

    expect(stats.hourBuckets, [0, 0, 0, 0, 0, 3]);
    expect(stats.peakBucket, 5);
    expect(bucketLabel(5), '20~24시');
    expect(bucketLabel(0), '0~4시');
  });

  test('과목별로 모으고 많은 순으로 정렬하며 과목 없음도 센다', () {
    final records = [
      _record(
        'a',
        DateTime(2026, 11, 9, 8),
        30,
        subjectId: 'math',
        subjectName: '수학',
      ),
      _record(
        'b',
        DateTime(2026, 11, 9, 10),
        45,
        subjectId: 'eng',
        subjectName: '영어',
      ),
      _record(
        'c',
        DateTime(2026, 11, 9, 14),
        30,
        subjectId: 'math',
        subjectName: '수학',
      ),
      _record('d', DateTime(2026, 11, 9, 16), 10),
    ];
    final stats = computeStats(records, StatsRange.today, now: _now);

    expect([for (final s in stats.subjects) s.name], ['수학', '영어', '과목 없음']);
    expect(stats.subjects.first.focus, const Duration(minutes: 60));
    expect(stats.subjects.last.subjectId, isNull);
  });

  test('과목 이름은 바뀐 현재 이름을 우선해서 쓸 수 있다', () {
    final records = [
      _record(
        'a',
        DateTime(2026, 11, 9, 8),
        30,
        subjectId: 'math',
        subjectName: '수학',
      ),
    ];
    final stats = computeStats(
      records,
      StatsRange.today,
      now: _now,
      subjectNameOf: (record) => '미적분',
    );

    expect(stats.subjects.single.name, '미적분');
  });

  test('복귀 후 평균은 이탈이 두 번 이상인 세션만 평균 낸다', () {
    final start = DateTime(2026, 11, 9, 20);
    // 이탈이 한 번뿐인 세션 — 복귀 후 평균 없음.
    final single = _record(
      'single',
      DateTime(2026, 11, 9, 8),
      30,
      logs: [
        _log(DateTime(2026, 11, 9, 8, 10), 2, DistractionReason.shortForm),
      ],
    );
    // 이탈 두 번 — 두 이탈 사이 구간(30분 − 2분 후 복귀 = 20분 구간)이 복귀 후 구간.
    final twice = _record(
      'twice',
      start,
      60,
      logs: [
        _log(
          start.add(const Duration(minutes: 10)),
          2,
          DistractionReason.shortForm,
        ),
        _log(
          start.add(const Duration(minutes: 32)),
          2,
          DistractionReason.shortForm,
        ),
      ],
    );
    final stats = computeStats([single, twice], StatsRange.today, now: _now);

    expect(stats.averageAfterReturn, const Duration(minutes: 20));
  });

  test('이탈이 3번 미만이면 인사이트 문장을 만들지 않는다', () {
    final start = DateTime(2026, 11, 9, 20);
    final few = computeStats(
      [
        _record(
          'a',
          start,
          60,
          logs: [
            _log(
              start.add(const Duration(minutes: 5)),
              1,
              DistractionReason.shortForm,
            ),
            _log(
              start.add(const Duration(minutes: 20)),
              1,
              DistractionReason.shortForm,
            ),
          ],
        ),
      ],
      StatsRange.today,
      now: _now,
    );
    expect(insightsFor(few), isEmpty);
  });

  test('인사이트는 가장 많은 이유와 시간대를 단정 없이 말한다', () {
    final start = DateTime(2026, 11, 9, 20);
    final stats = computeStats(
      [
        _record(
          'a',
          start,
          90,
          logs: [
            _log(
              start.add(const Duration(minutes: 5)),
              1,
              DistractionReason.shortForm,
            ),
            _log(
              start.add(const Duration(minutes: 20)),
              1,
              DistractionReason.shortForm,
            ),
            _log(
              start.add(const Duration(minutes: 40)),
              1,
              DistractionReason.messenger,
            ),
          ],
        ),
      ],
      StatsRange.today,
      now: _now,
    );
    final lines = insightsFor(stats);

    expect(lines, hasLength(2));
    expect(lines[0], contains(DistractionReason.shortForm.label));
    expect(lines[0], contains('67%'));
    expect(lines[1], contains('20~24시'));
  });
}
