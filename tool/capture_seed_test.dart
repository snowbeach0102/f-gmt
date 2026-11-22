// PDF 용 앱 화면을 찍을 때 쓰는 예시 기록(JSON)을 만든다.
// 앱 코드(StudyStore)가 저장하는 모양 그대로 SharedPreferences 에 담긴 값을 파일로 내보낸다.
//
//   flutter test tool/capture_seed_test.dart
//
// 결과: docs/pdf/v1.1/capture/seed.json  (키: records_v1, subjects_v1, memos_v1, settings_v1)
// 날짜는 2026-11-16 21:30 을 "지금"으로 보고 거꾸로 센다. 실제 사용자 기록이 아니라 예시다.
import 'dart:convert';
import 'dart:io';

import 'package:f_gmt_main/data/study_store.dart';
import 'package:f_gmt_main/models/app_settings.dart';
import 'package:f_gmt_main/models/break_span.dart';
import 'package:f_gmt_main/models/distraction_log.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/models/study_record.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime _day(int daysAgo, int hour, [int minute = 0]) =>
    DateTime(2026, 11, 16 - daysAgo, hour, minute);

StudyRecord _record(
  String id,
  DateTime start,
  int minutes, {
  List<(int, int, DistractionReason, bool)> away = const [],
  int breakMinutes = 0,
  String? subjectId,
  String? subjectName,
  int goalMinutes = 0,
  String? goalText,
}) {
  return StudyRecord(
    id: id,
    startedAt: start,
    endedAt: start.add(Duration(minutes: minutes)),
    goal: goalMinutes == 0 ? null : Duration(minutes: goalMinutes),
    goalText: goalText,
    logs: [
      for (final (at, length, reason, mission) in away)
        DistractionLog(
          leftAt: start.add(Duration(minutes: at)),
          returnedAt: start.add(Duration(minutes: at, seconds: length)),
        )
          ..reason = reason
          ..missionDone = mission,
    ],
    breaks: breakMinutes == 0
        ? const []
        : [
            BreakSpan(
              startedAt: start.add(Duration(minutes: minutes ~/ 2)),
              endedAt: start.add(
                Duration(minutes: minutes ~/ 2 + breakMinutes),
              ),
            ),
          ],
    subjectId: subjectId,
    subjectName: subjectName,
  );
}

void main() {
  test('예시 기록을 JSON 으로 내보낸다', () async {
    // 도구용 테스트라 test/ 밖에서 쓴다. 경고를 알고 쓰는 것이다.
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = StudyStore(prefs);

    final math = store.addSubject('수학')!;
    final eng = store.addSubject('영어')!;
    final korean = store.addSubject('국어')!;
    final coding = store.addSubject('코딩')!;
    const sf = DistractionReason.shortForm;
    const ms = DistractionReason.messenger;
    const st = DistractionReason.stuck;
    const study = DistractionReason.studyApp;

    final rows = <StudyRecord>[
      _record(
        'r1',
        _day(0, 18, 30),
        75,
        away: [(18, 150, sf, false), (41, 80, sf, false), (62, 200, st, true)],
        breakMinutes: 5,
        subjectId: math.id,
        subjectName: '수학',
        goalMinutes: 60,
        goalText: '이차함수 꼭짓점 문제 5개 풀기',
      ),
      _record(
        'r2',
        _day(0, 16),
        45,
        away: [(12, 60, ms, false)],
        subjectId: eng.id,
        subjectName: '영어',
        goalMinutes: 40,
      ),
      _record(
        'r3',
        _day(1, 21),
        90,
        away: [
          (20, 120, sf, false),
          (38, 90, sf, false),
          (55, 60, study, false),
          (70, 300, sf, true),
        ],
        breakMinutes: 10,
        subjectId: math.id,
        subjectName: '수학',
      ),
      _record(
        'r4',
        _day(1, 14),
        50,
        subjectId: korean.id,
        subjectName: '국어',
        goalMinutes: 50,
      ),
      _record(
        'r5',
        _day(2, 20, 30),
        60,
        away: [(15, 100, ms, false), (35, 70, sf, false)],
        subjectId: coding.id,
        subjectName: '코딩',
      ),
      _record(
        'r6',
        _day(3, 22),
        80,
        away: [(10, 180, sf, false), (30, 150, sf, true), (52, 120, ms, false)],
        breakMinutes: 5,
        subjectId: math.id,
        subjectName: '수학',
      ),
      _record('r7', _day(4, 19), 55, away: [(25, 90, st, false)]),
      _record(
        'r8',
        _day(5, 20),
        40,
        subjectId: eng.id,
        subjectName: '영어',
        goalMinutes: 40,
      ),
      _record(
        'r9',
        _day(6, 21),
        65,
        away: [(14, 140, sf, false), (44, 110, sf, false)],
        subjectId: korean.id,
        subjectName: '국어',
      ),
      _record(
        'r10',
        _day(9, 20),
        70,
        away: [(22, 130, sf, false)],
        subjectId: math.id,
        subjectName: '수학',
      ),
    ];
    for (final r in rows) {
      store.upsertRecord(r);
    }
    store.addMemo(
      '이차함수 꼭짓점 구하는 공식이 자꾸 헷갈려요',
      at: _day(0, 19, 40),
      sessionId: 'r1',
      subjectName: '수학',
    );
    store.addMemo(
      'to부정사랑 동명사 차이',
      at: _day(0, 16, 50),
      sessionId: 'r2',
      subjectName: '영어',
    );
    final solved = store.addMemo(
      '현재완료 시제는 언제 쓰나요?',
      at: _day(2, 20, 50),
      subjectName: '영어',
    )!;
    store.setMemoResolved(solved.id, true);
    store.updateSettings(
      AppSettings(
        defaultGoalMinutes: 25,
        pomodoroEnabled: true,
        maxBreakMinutes: 10,
        lastSubjectId: math.id,
      ),
    );

    await store.saved; // 저장이 끝난 뒤에 읽는다
    final out = <String, String>{
      for (final key in prefs.getKeys()) key: prefs.getString(key) ?? '',
    };
    final file = File('docs/pdf/v1.1/capture/seed.json');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(out));
    expect(out.keys, containsAll(['records_v1', 'subjects_v1', 'memos_v1']));
  });
}
