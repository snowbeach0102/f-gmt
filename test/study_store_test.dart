import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:f_gmt_main/data/study_store.dart';
import 'package:f_gmt_main/models/app_settings.dart';
import 'package:f_gmt_main/models/break_span.dart';
import 'package:f_gmt_main/models/distraction_log.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/models/study_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

StudyRecord _record(
  String id,
  DateTime start, {
  int minutes = 30,
  String? subjectId,
  String? subjectName,
}) {
  return StudyRecord(
    id: id,
    startedAt: start,
    endedAt: start.add(Duration(minutes: minutes)),
    goal: const Duration(minutes: 25),
    logs: [
      DistractionLog(
        leftAt: start.add(const Duration(minutes: 10)),
        returnedAt: start.add(const Duration(minutes: 12)),
      )..reason = DistractionReason.shortForm,
    ],
    breaks: [
      BreakSpan(
        startedAt: start.add(const Duration(minutes: 20)),
        endedAt: start.add(const Duration(minutes: 25)),
      ),
    ],
    subjectId: subjectId,
    subjectName: subjectName,
  );
}

Future<StudyStore> _reopen() async =>
    StudyStore(await SharedPreferences.getInstance());

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('모델 JSON', () {
    test('기록은 저장했다 읽어도 같은 내용이다', () {
      final start = DateTime(2026, 11, 9, 20);
      final original = _record('a', start, subjectId: 's1', subjectName: '수학');
      final copy = StudyRecord.fromJson(
        jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
      );

      expect(copy.id, 'a');
      expect(copy.startedAt, start);
      expect(copy.goal, const Duration(minutes: 25));
      expect(copy.subjectName, '수학');
      expect(copy.logs.single.reason, DistractionReason.shortForm);
      expect(copy.logs.single.duration, const Duration(minutes: 2));
      expect(copy.breakTotal, const Duration(minutes: 5));
      expect(copy.focusTime, const Duration(minutes: 25));
      expect(copy.goalReached, isTrue);
    });

    test('모르는 이유 코드는 미선택으로 읽는다', () {
      expect(DistractionReason.fromCode('없는코드'), DistractionReason.unselected);
      expect(DistractionReason.fromCode(null), DistractionReason.unselected);
      expect(
        DistractionReason.fromCode(DistractionReason.shortForm.code),
        DistractionReason.shortForm,
      );
    });

    test('설정은 비어 있는 값과 잘못된 테마를 기본값으로 읽는다', () {
      final settings = AppSettings.fromJson({'themeMode': '이상한값'});
      expect(settings.themeMode, ThemeMode.system);
      expect(settings.pomodoroEnabled, isFalse);
      expect(settings.pomodoroFocusMinutes, 25);
      expect(settings.defaultGoalMinutes, isNull);
    });

    test('설정 copyWith 는 비우기 옵션으로 값을 지울 수 있다', () {
      const settings = AppSettings(defaultGoalMinutes: 30, maxBreakMinutes: 10);
      final cleared = settings.copyWith(
        clearDefaultGoal: true,
        clearMaxBreak: true,
      );
      expect(cleared.defaultGoalMinutes, isNull);
      expect(cleared.maxBreakMinutes, isNull);
      expect(settings.copyWith(pomodoroEnabled: true).defaultGoalMinutes, 30);
    });
  });

  group('기록', () {
    test('저장한 기록은 다시 열어도 최근 순서로 남는다', () async {
      final store = await _reopen();
      store.upsertRecord(_record('old', DateTime(2026, 11, 7, 20)));
      store.upsertRecord(_record('new', DateTime(2026, 11, 9, 20)));
      await store.saved;

      final reopened = await _reopen();
      expect([for (final r in reopened.records) r.id], ['new', 'old']);
    });

    test('같은 번호로 다시 저장하면 새로 늘지 않고 바뀐다', () async {
      final store = await _reopen();
      final start = DateTime(2026, 11, 9, 20);
      store.upsertRecord(_record('a', start, minutes: 30));
      store.upsertRecord(_record('a', start, minutes: 50));

      expect(store.records, hasLength(1));
      expect(store.records.single.elapsed, const Duration(minutes: 50));
    });

    test('기록을 지우면 저장소에서도 사라진다', () async {
      final store = await _reopen();
      store.upsertRecord(_record('a', DateTime(2026, 11, 9, 20)));
      store.deleteRecord('a');
      await store.saved;

      expect((await _reopen()).records, isEmpty);
    });

    test('깨진 저장 내용은 건너뛰고 앱이 멈추지 않는다', () async {
      final good = jsonEncode(
        _record('ok', DateTime(2026, 11, 9, 20)).toJson(),
      );
      SharedPreferences.setMockInitialValues({
        'records_v1': '[$good, {"id": 3}, "깨짐"]',
        'subjects_v1': '이건 JSON 이 아니에요',
        'settings_v1': '[1, 2]',
      });
      final store = await _reopen();

      expect([for (final r in store.records) r.id], ['ok']);
      expect(store.subjects, isEmpty);
      expect(store.settings.pomodoroEnabled, isFalse);
    });

    test('기록의 과목을 바꾸거나 없앨 수 있다', () async {
      final store = await _reopen();
      final math = store.addSubject('수학')!;
      store.upsertRecord(_record('a', DateTime(2026, 11, 9, 20)));

      store.changeRecordSubject('a', math);
      expect(store.records.single.subjectId, math.id);
      expect(store.subjectNameOf(store.records.single), '수학');

      store.changeRecordSubject('a', null);
      expect(store.records.single.subjectId, isNull);
      expect(store.subjectNameOf(store.records.single), isNull);
    });
  });

  group('과목', () {
    test('빈 이름과 겹치는 이름(대소문자 무시)은 만들 수 없다', () async {
      final store = await _reopen();
      expect(store.addSubject('  '), isNull);
      expect(store.addSubject('English'), isNotNull);
      expect(store.addSubject('english'), isNull);
      expect(store.subjects, hasLength(1));
    });

    test('이름은 앞뒤 공백을 지우고 색은 돌아가며 정해진다', () async {
      final store = await _reopen();
      final names = ['국어', '수학', '영어', '과학', '사회', '한국사', '코딩'];
      for (final name in names) {
        store.addSubject(' $name ');
      }
      expect(store.subjects.first.name, '국어');
      expect(store.subjects.map((s) => s.colorIndex).toSet().length, 6);
      expect(store.subjects.last.colorIndex, store.subjects.first.colorIndex);
    });

    test('이름 바꾸기는 겹치거나 비면 거절하고 자기 이름은 허용한다', () async {
      final store = await _reopen();
      final a = store.addSubject('A')!;
      store.addSubject('B');

      expect(store.renameSubject(a.id, 'b'), isFalse);
      expect(store.renameSubject(a.id, ' '), isFalse);
      expect(store.renameSubject(a.id, 'a'), isTrue);
      expect(store.renameSubject(a.id, 'C'), isTrue);
      expect(store.subjectById(a.id)!.name, 'C');
    });

    test('과목을 지워도 기록에는 이름이 남는다', () async {
      final store = await _reopen();
      final math = store.addSubject('수학')!;
      store.upsertRecord(
        _record(
          'a',
          DateTime(2026, 11, 9, 20),
          subjectId: math.id,
          subjectName: '수학',
        ),
      );
      store.deleteSubject(math.id);

      expect(store.subjects, isEmpty);
      expect(store.subjectNameOf(store.records.single), '수학');
    });

    test('마지막으로 쓴 과목을 지우면 설정에서도 비운다', () async {
      final store = await _reopen();
      final math = store.addSubject('수학')!;
      store.updateSettings(store.settings.copyWith(lastSubjectId: math.id));
      store.deleteSubject(math.id);

      expect(store.settings.lastSubjectId, isNull);
    });
  });

  group('질문 메모', () {
    test('빈 메모는 만들지 않고 새 메모가 위에 온다', () async {
      final store = await _reopen();
      expect(store.addMemo('   '), isNull);

      store.addMemo('첫 번째', at: DateTime(2026, 11, 9, 20));
      store.addMemo('두 번째', at: DateTime(2026, 11, 9, 21));
      expect([for (final m in store.memos) m.text], ['두 번째', '첫 번째']);
    });

    test('해결 표시와 삭제가 저장된다', () async {
      final store = await _reopen();
      final memo = store.addMemo('미분 공식', sessionId: 's1', subjectName: '수학')!;
      store.setMemoResolved(memo.id, true);
      await store.saved;

      var reopened = await _reopen();
      expect(reopened.memos.single.resolved, isTrue);
      expect(reopened.memos.single.sessionId, 's1');
      expect(reopened.memos.single.subjectName, '수학');

      reopened.deleteMemo(memo.id);
      await reopened.saved;
      reopened = await _reopen();
      expect(reopened.memos, isEmpty);
    });
  });

  group('설정과 전체 삭제', () {
    test('설정은 다시 열어도 그대로다', () async {
      final store = await _reopen();
      store.updateSettings(
        const AppSettings(
          defaultGoalMinutes: 45,
          maxBreakMinutes: 10,
          pomodoroEnabled: true,
          pomodoroFocusMinutes: 50,
          pomodoroRestMinutes: 10,
          themeMode: ThemeMode.dark,
        ),
      );
      await store.saved;

      final settings = (await _reopen()).settings;
      expect(settings.defaultGoalMinutes, 45);
      expect(settings.maxBreakMinutes, 10);
      expect(settings.pomodoroEnabled, isTrue);
      expect(settings.pomodoroFocusMinutes, 50);
      expect(settings.pomodoroRestMinutes, 10);
      expect(settings.themeMode, ThemeMode.dark);
    });

    test('전체 삭제는 기록·과목·메모만 지우고 설정은 남긴다', () async {
      final store = await _reopen();
      store.addSubject('수학');
      store.addMemo('질문');
      store.upsertRecord(_record('a', DateTime(2026, 11, 9, 20)));
      store.updateSettings(const AppSettings(themeMode: ThemeMode.dark));
      store.clearData();
      await store.saved;

      final reopened = await _reopen();
      expect(reopened.records, isEmpty);
      expect(reopened.subjects, isEmpty);
      expect(reopened.memos, isEmpty);
      expect(reopened.settings.themeMode, ThemeMode.dark);
    });

    test('저장소 없이 만들면 메모리에만 두고 알림은 준다', () {
      final store = StudyStore();
      var notified = 0;
      store.addListener(() => notified++);
      store.addSubject('수학');
      store.upsertRecord(_record('a', DateTime(2026, 11, 9, 20)));

      expect(store.records, hasLength(1));
      expect(notified, 2);
    });
  });
}
