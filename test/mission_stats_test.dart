// 복귀 미션 비교(통계): 이탈 기록의 미션 결과, 집중 구간 계산, 3분 이상 이탈끼리의 묶음, 관찰 문장.
import 'package:f_gmt_main/models/distraction_log.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/models/study_record.dart';
import 'package:f_gmt_main/platform/screen_events.dart';
import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/session/session_summary.dart';
import 'package:f_gmt_main/stats/stats_calculator.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _day = DateTime(2026, 11, 9, 20);

/// [startMinute] 분에 나가서 [awayMinutes] 분 뒤에 돌아온 이탈 하나. 미션 결과와 사유를 정해 만든다.
DistractionLog _log(
  int startMinute,
  int awayMinutes, {
  MissionOutcome outcome = MissionOutcome.none,
  DistractionReason reason = DistractionReason.shortForm,
  DateTime? base,
}) {
  final leftAt = (base ?? _day).add(Duration(minutes: startMinute));
  return DistractionLog(
      leftAt: leftAt,
      returnedAt: leftAt.add(Duration(minutes: awayMinutes)),
    )
    ..reason = reason
    ..missionShown = outcome != MissionOutcome.none
    ..missionDone = outcome == MissionOutcome.done;
}

StudyRecord _record(
  List<DistractionLog> logs, {
  String id = 'r',
  DateTime? start,
  int minutes = 90,
}) {
  final startedAt = start ?? _day;
  return StudyRecord(
    id: id,
    startedAt: startedAt,
    endedAt: startedAt.add(Duration(minutes: minutes)),
    logs: logs,
  );
}

MissionGroup _group(
  MissionOutcome outcome, {
  int count = 0,
  int afterCount = 0,
  Duration? afterAverage,
}) => MissionGroup(
  outcome: outcome,
  count: count,
  averageAway: null,
  afterReturnCount: afterCount,
  averageAfterReturn: afterAverage,
);

MissionComparison _comparison({
  required int doneCount,
  Duration? doneAverage,
  required int noneCount,
  Duration? noneAverage,
}) => MissionComparison([
  _group(
    MissionOutcome.done,
    count: doneCount,
    afterCount: doneCount,
    afterAverage: doneAverage,
  ),
  _group(MissionOutcome.skipped),
  _group(
    MissionOutcome.none,
    count: noneCount,
    afterCount: noneCount,
    afterAverage: noneAverage,
  ),
]);

void main() {
  group('이탈 기록의 미션 결과', () {
    test('마침 / 건너뜀 / 안 떴음으로 나뉜다', () {
      expect(
        _log(0, 4, outcome: MissionOutcome.done).missionOutcome,
        MissionOutcome.done,
      );
      expect(
        _log(0, 4, outcome: MissionOutcome.skipped).missionOutcome,
        MissionOutcome.skipped,
      );
      expect(_log(0, 4).missionOutcome, MissionOutcome.none);
    });

    test('JSON 왕복에서 그대로 유지된다', () {
      for (final outcome in MissionOutcome.values) {
        final restored = DistractionLog.fromJson(
          _log(0, 4, outcome: outcome).toJson(),
        );
        expect(restored.missionOutcome, outcome);
      }
    });

    test('옛 기록: 미션을 마친 것은 떴던 것으로 읽고, 항목이 없으면 안 떴음으로 읽는다', () {
      final base = _log(0, 4).toJson()
        ..remove('missionDone')
        ..remove('missionShown');

      expect(DistractionLog.fromJson(base).missionOutcome, MissionOutcome.none);
      expect(
        DistractionLog.fromJson({...base, 'missionDone': true}).missionOutcome,
        MissionOutcome.done,
      );
      // 옛 기록의 "건너뜀"은 알림만 모드와 구별할 수 없어 안 떴음으로 남는다.
      expect(
        DistractionLog.fromJson({...base, 'missionDone': false}).missionOutcome,
        MissionOutcome.none,
      );
    });
  });

  group('세션이 미션 결과를 적는다', () {
    late DateTime clock;
    late FocusSession session;

    void advance(Duration d) => clock = clock.add(d);

    void leaveApp() {
      session.onLifecycle(AppLifecycleState.inactive);
      session.onLifecycle(AppLifecycleState.paused);
    }

    setUp(() {
      clock = _day;
      session = FocusSession(now: () => clock)..start();
    });

    test('미션을 마치면 마침', () {
      leaveApp();
      advance(missionAfter);
      session.beginMission();
      advance(const Duration(seconds: 20));
      session.finishMission(done: true);

      expect(session.logs.single.missionOutcome, MissionOutcome.done);
    });

    test('건너뛰면 건너뜀', () {
      leaveApp();
      advance(missionAfter);
      session.beginMission();
      advance(const Duration(seconds: 15));
      session.finishMission(done: false);

      expect(session.logs.single.missionOutcome, MissionOutcome.skipped);
    });

    test('미션을 시작한 뒤 마치기 전에 화면이 꺼져 닫히면 건너뜀', () {
      leaveApp();
      advance(missionAfter);
      session.beginMission();
      advance(const Duration(seconds: 30));
      session.onScreen(ScreenEvent.off);

      expect(session.logs.single.missionOutcome, MissionOutcome.skipped);
    });

    test('미션이 시작되지 않고 돌아오면 안 떴음', () {
      leaveApp();
      advance(const Duration(minutes: 1));
      session.onLifecycle(AppLifecycleState.resumed);

      expect(session.logs.single.missionOutcome, MissionOutcome.none);
    });

    test('앱을 떠나 있지 않아 미션을 못 시작하면 아무것도 적지 않는다', () {
      expect(session.beginMission(), isFalse);
      expect(session.logs, isEmpty);
    });
  });

  group('이탈 뒤 집중 구간', () {
    test('확정 이탈마다 돌아와 다음 확정 이탈까지의 구간이 들어 있고 마지막 이탈은 빠진다', () {
      final first = _log(10, 4); // 20:10~20:14
      final second = _log(30, 5); // 20:30~20:35
      final third = _log(60, 3); // 21:00~21:03, 세션 종료(21:30)로 끊김
      final summary = SessionSummary.from(
        startedAt: _day,
        endedAt: _day.add(const Duration(minutes: 90)),
        logs: [first, second, third],
      );

      expect(summary.afterReturnByLog[first], const Duration(minutes: 16));
      expect(summary.afterReturnByLog[second], const Duration(minutes: 25));
      expect(summary.afterReturnByLog.containsKey(third), isFalse);
    });

    test('확정이 아닌 이탈은 구간을 끊지 않고 그 시간만 뺀다', () {
      final first = _log(10, 4);
      final study = _log(20, 2, reason: DistractionReason.studyApp); // 제외
      final second = _log(40, 3);
      final summary = SessionSummary.from(
        startedAt: _day,
        endedAt: _day.add(const Duration(minutes: 90)),
        logs: [first, study, second],
      );

      // 20:14 ~ 20:40 = 26분에서 제외 이탈 2분을 뺀다.
      expect(summary.afterReturnByLog[first], const Duration(minutes: 24));
      expect(summary.afterReturnByLog.containsKey(study), isFalse);
    });
  });

  group('3분 이상 이탈의 미션 비교', () {
    final now = DateTime(2026, 11, 9, 23);

    StudyStats statsOf(List<StudyRecord> records) =>
        computeStats(records, StatsRange.week, now: now);

    test('기록이 없으면 세 묶음 모두 비어 있다', () {
      final stats = statsOf(const []);

      expect(stats.mission.groups.map((g) => g.outcome), MissionOutcome.values);
      expect(stats.mission.eligibleCount, 0);
      expect(stats.mission.hasMission, isFalse);
      for (final group in stats.mission.groups) {
        expect(group.count, 0);
        expect(group.averageAway, isNull);
        expect(group.averageAfterReturn, isNull);
      }
    });

    test('마침·건너뜀·안 떴음으로 나누고 3분 미만 이탈은 뺀다', () {
      final stats = statsOf([
        _record([
          _log(10, 4, outcome: MissionOutcome.done), // 이후 집중 20:14~20:30 = 16분
          _log(30, 5, outcome: MissionOutcome.skipped), // 20:35~20:50 = 15분
          _log(50, 8), // 20:58~21:10 = 12분
          _log(70, 2), // 3분 미만: 비교에서 빠진다
          _log(80, 3), // 정확히 3분: 들어간다. 21:23~21:30 = 세션 종료로 끊겨 구간 없음
        ]),
      ]);
      final done = stats.mission.of(MissionOutcome.done);
      final skipped = stats.mission.of(MissionOutcome.skipped);
      final none = stats.mission.of(MissionOutcome.none);

      expect(done.count, 1);
      expect(done.averageAway, const Duration(minutes: 4));
      expect(done.afterReturnCount, 1);
      expect(done.averageAfterReturn, const Duration(minutes: 16));

      expect(skipped.count, 1);
      expect(skipped.averageAway, const Duration(minutes: 5));
      expect(skipped.averageAfterReturn, const Duration(minutes: 15));

      expect(none.count, 2);
      expect(none.averageAway, const Duration(minutes: 5, seconds: 30));
      expect(none.afterReturnCount, 1);
      expect(none.averageAfterReturn, const Duration(minutes: 12));

      expect(stats.mission.eligibleCount, 4);
      expect(stats.mission.shownCount, 2);
      expect(stats.mission.hasMission, isTrue);
    });

    test('확정 이탈만 센다: 제외·미확정은 들어가지 않는다', () {
      final stats = statsOf([
        _record([
          _log(
            10,
            5,
            outcome: MissionOutcome.done,
            reason: DistractionReason.studyApp,
          ),
          _log(
            30,
            5,
            outcome: MissionOutcome.done,
            reason: DistractionReason.unselected,
          ),
          _log(
            50,
            5,
            outcome: MissionOutcome.done,
            reason: DistractionReason.stuck,
          ),
        ]),
      ]);

      expect(stats.mission.of(MissionOutcome.done).count, 1);
    });

    test('미션이 한 번도 안 떴으면 안 떴음 묶음만 차고 비교는 보이지 않는다', () {
      final stats = statsOf([
        _record([_log(10, 6), _log(40, 7)]),
      ]);

      expect(stats.mission.of(MissionOutcome.none).count, 2);
      expect(stats.mission.hasMission, isFalse);
    });

    test('고른 기간 밖의 기록은 넣지 않는다', () {
      final stats = statsOf([
        _record([
          _log(10, 6, outcome: MissionOutcome.done),
        ], start: DateTime(2026, 10, 1, 20)),
      ]);

      expect(stats.mission.eligibleCount, 0);
    });

    test('여러 세션을 합쳐 평균을 낸다', () {
      final stats = statsOf([
        _record([
          _log(10, 4, outcome: MissionOutcome.done),
          _log(40, 3),
        ], id: 'a'),
        _record(
          [
            _log(
              10,
              6,
              outcome: MissionOutcome.done,
              base: DateTime(2026, 11, 8, 20),
            ),
            _log(40, 3, base: DateTime(2026, 11, 8, 20)),
          ],
          id: 'b',
          start: DateTime(2026, 11, 8, 20),
        ),
      ]);
      final done = stats.mission.of(MissionOutcome.done);

      expect(done.count, 2);
      expect(done.averageAway, const Duration(minutes: 5));
      // 두 세션 모두 첫 이탈 뒤 집중 구간이 있다: (20:14~20:40 = 26분), (20:16~20:40 = 24분)
      expect(done.afterReturnCount, 2);
      expect(done.averageAfterReturn, const Duration(minutes: 25));
    });
  });

  group('미션 비교 관찰 문장', () {
    test('두 묶음 모두 잴 수 있는 이탈이 3건 이상이어야 만든다', () {
      expect(
        missionObservation(
          _comparison(
            doneCount: 2,
            doneAverage: const Duration(minutes: 15),
            noneCount: 5,
            noneAverage: const Duration(minutes: 10),
          ),
        ),
        isNull,
      );
      expect(
        missionObservation(
          _comparison(
            doneCount: 5,
            doneAverage: const Duration(minutes: 15),
            noneCount: 2,
            noneAverage: const Duration(minutes: 10),
          ),
        ),
        isNull,
      );
    });

    test('차이를 보이는 대로 적는다: 길었어요 / 짧았어요 / 비슷했어요', () {
      String? sentence(int done, int none) => missionObservation(
        _comparison(
          doneCount: 3,
          doneAverage: Duration(minutes: done),
          noneCount: 3,
          noneAverage: Duration(minutes: none),
        ),
      );

      expect(sentence(15, 12), '복귀 후 집중 구간: 미션을 마친 쪽이 3분 0초 더 길었어요');
      expect(sentence(9, 12), '복귀 후 집중 구간: 미션을 마친 쪽이 3분 0초 더 짧았어요');
      expect(sentence(12, 12), '복귀 후 집중 구간: 미션을 마친 쪽과 미션이 없던 쪽이 비슷했어요');
    });
  });
}
