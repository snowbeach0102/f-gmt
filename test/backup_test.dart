import 'dart:convert';
import 'dart:typed_data';

import 'package:f_gmt_main/data/backup.dart';
import 'package:f_gmt_main/data/study_store.dart';
import 'package:f_gmt_main/models/app_settings.dart';
import 'package:f_gmt_main/models/break_span.dart';
import 'package:f_gmt_main/models/distraction_log.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/models/nudge_level.dart';
import 'package:f_gmt_main/models/study_memo.dart';
import 'package:f_gmt_main/models/study_record.dart';
import 'package:f_gmt_main/models/subject.dart';
import 'package:f_gmt_main/platform/backup_platform.dart';
import 'package:f_gmt_main/platform/backup_scope.dart';
import 'package:f_gmt_main/ui/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 이탈 한 번(미션 기록 포함)과 휴식 한 번이 있는 기록.
StudyRecord _record(
  String id,
  DateTime start, {
  int minutes = 30,
  String? subjectId,
  String? subjectName,
  String? goalText,
}) {
  return StudyRecord(
    id: id,
    startedAt: start,
    endedAt: start.add(Duration(minutes: minutes)),
    goal: const Duration(minutes: 25),
    logs: [
      DistractionLog(
          leftAt: start.add(const Duration(minutes: 10)),
          returnedAt: start.add(const Duration(minutes: 14)),
        )
        ..reason = DistractionReason.shortForm
        ..missionShown = true
        ..missionDone = true,
    ],
    breaks: [
      BreakSpan(
        startedAt: start.add(const Duration(minutes: 20)),
        endedAt: start.add(const Duration(minutes: 25)),
      ),
    ],
    subjectId: subjectId,
    subjectName: subjectName,
    goalText: goalText,
  );
}

StudyMemo _memo(String id, DateTime at, {String? sessionId}) => StudyMemo(
  id: id,
  text: '질문 $id',
  createdAt: at,
  sessionId: sessionId,
  subjectName: '수학',
);

/// 기록 둘, 과목 둘, 메모 하나가 있는 저장소.
StudyStore _filledStore() {
  final store = StudyStore();
  store.upsertRecord(
    _record(
      'r1',
      DateTime(2026, 11, 9, 20),
      subjectId: 's1',
      subjectName: '수학',
      goalText: '미적분 3장',
    ),
  );
  store.upsertRecord(_record('r2', DateTime(2026, 11, 10, 21)));
  store.addSubject('수학');
  store.addSubject('영어');
  store.addMemo('로피탈 정리가 왜 되지?', at: DateTime(2026, 11, 9, 20, 30));
  return store;
}

/// 다른 폰에서 만든 것처럼 번호가 다른 백업 글자를 만든다.
String _backupText({
  List<StudyRecord> records = const [],
  List<Subject> subjects = const [],
  List<StudyMemo> memos = const [],
}) => encodeBackup(
  records: records,
  subjects: subjects,
  memos: memos,
  now: DateTime(2026, 11, 20, 9, 30),
);

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('백업 파일 만들기·읽기', () {
    test('앱 표시와 형식 번호, 기록·과목·메모 세 목록을 담고 설정은 담지 않는다', () {
      final store = _filledStore();
      store.updateSettings(
        store.settings.copyWith(nudgeLevel: NudgeLevel.notifyMission),
      );
      final json = jsonDecode(
        store.exportBackup(now: DateTime(2026, 11, 20, 9, 30)),
      ) as Map<String, dynamic>;

      expect(json['app'], 'f_gmt');
      expect(json['format'], 1);
      expect(
        DateTime.parse(json['exportedAt'] as String),
        DateTime(2026, 11, 20, 9, 30),
      );
      expect((json['records'] as List), hasLength(2));
      expect((json['subjects'] as List), hasLength(2));
      expect((json['memos'] as List), hasLength(1));
      expect(json.keys, isNot(contains('settings')));
      expect(json.keys, isNot(contains('active')));
    });

    test('내보냈다 읽으면 기록·과목·메모가 그대로다(이탈·휴식·미션 기록 포함)', () {
      final store = _filledStore();
      final contents = parseBackup(store.exportBackup());

      String dump(List<dynamic> items) =>
          jsonEncode([for (final item in items) item.toJson()]);
      expect(dump(contents.records), dump(store.records));
      expect(dump(contents.subjects), dump(store.subjects));
      expect(dump(contents.memos), dump(store.memos));
      expect(contents.skipped, 0);
      expect(contents.records.first.logs.single.missionDone, isTrue);
      expect(
        contents.records.firstWhere((r) => r.id == 'r1').goalText,
        '미적분 3장',
      );
    });

    test('파일 이름에는 날짜와 시각이 들어간다', () {
      expect(
        backupFileName(DateTime(2026, 11, 23, 21, 5)),
        'focus_recovery_backup_2026-11-23_2105.json',
      );
    });

    test('이 앱이 만든 파일이 아니면 읽지 않는다', () {
      for (final text in [
        'hello',
        '',
        '[1, 2, 3]',
        '{"records": []}',
        '{"app": "other", "format": 1}',
        '{"app": "f_gmt"}',
        '{"app": "f_gmt", "format": "1"}',
      ]) {
        expect(
          () => parseBackup(text),
          throwsA(isA<BackupFormatException>()),
          reason: text,
        );
      }
      // 글자로 읽을 수 없는 파일(사진 등)도 같은 안내로 막는다.
      expect(
        () => parseBackupBytes([0xFF, 0xFE, 0x00, 0xC3, 0x28]),
        throwsA(isA<BackupFormatException>()),
      );
    });

    test('더 새로운 형식의 파일은 앱을 새로 받으라고 안내한다', () {
      expect(
        () => parseBackup('{"app": "f_gmt", "format": 2, "records": []}'),
        throwsA(
          isA<BackupFormatException>().having(
            (e) => e.message,
            'message',
            contains('새로운 버전'),
          ),
        ),
      );
    });

    test('맨 앞에 보이지 않는 표시(BOM)가 붙어 있어도 읽는다', () {
      final text = '﻿${_filledStore().exportBackup()}';
      expect(parseBackup(text).records, hasLength(2));
    });

    test('깨진 항목은 건너뛰고 나머지를 읽는다', () {
      final json =
          jsonDecode(_filledStore().exportBackup()) as Map<String, dynamic>;
      (json['records'] as List).add({'id': 'broken'}); // 필수 값이 없다
      (json['memos'] as List).add('이상한 항목');
      final contents = parseBackup(jsonEncode(json));

      expect(contents.records, hasLength(2));
      expect(contents.memos, hasLength(1));
      expect(contents.skipped, 2);
    });

    test('목록이 없는 파일은 빈 백업으로 읽는다', () {
      final contents = parseBackup('{"app": "f_gmt", "format": 1}');
      expect(contents.isEmpty, isTrue);
      expect(contents.skipped, 0);
      expect(contents.exportedAt, isNull);
    });
  });

  group('백업 합치기', () {
    test('빈 폰에 합치면 모두 들어오고 기록은 최근 것이 먼저다', () {
      final backup = parseBackup(_filledStore().exportBackup());
      final store = StudyStore();

      final result = store.mergeBackup(backup);

      expect(result.records, 2);
      expect(result.subjects, 2);
      expect(result.memos, 1);
      expect(result.alreadyHad, 0);
      expect([for (final r in store.records) r.id], ['r2', 'r1']);
      expect([for (final s in store.subjects) s.name], ['수학', '영어']);
      expect(store.memos.single.text, '로피탈 정리가 왜 되지?');
    });

    test('내보낸 것을 새 폰에 합치면 같은 백업이 다시 만들어진다', () {
      final original = _filledStore();
      final fresh = StudyStore()
        ..mergeBackup(parseBackup(original.exportBackup()));

      List<dynamic> summary(StudyStore s) => [
        for (final r in s.records) r.toJson(),
        for (final subject in s.subjects) subject.toJson(),
        for (final m in s.memos) m.toJson(),
      ];
      expect(jsonEncode(summary(fresh)), jsonEncode(summary(original)));
    });

    test('같은 번호가 있으면 이 폰의 것을 그대로 둔다', () {
      final store = StudyStore();
      store.upsertRecord(_record('r1', DateTime(2026, 11, 9, 20), minutes: 10));
      final backup = parseBackup(
        _backupText(
          records: [_record('r1', DateTime(2026, 11, 9, 20), minutes: 90)],
        ),
      );

      final result = store.mergeBackup(backup);

      expect(result.records, 0);
      expect(result.alreadyHad, 1);
      expect(store.records.single.elapsed, const Duration(minutes: 10));
    });

    test('같은 파일을 두 번 합쳐도 두 번째는 아무것도 바뀌지 않는다', () {
      final backup = parseBackup(_filledStore().exportBackup());
      final store = StudyStore()..mergeBackup(backup);
      var notified = 0;
      store.addListener(() => notified++);

      final second = store.mergeBackup(backup);

      expect(second.nothingNew, isTrue);
      expect(second.alreadyHad, 5); // 기록 2 + 과목 2 + 메모 1
      expect(notified, 0);
      expect(store.records, hasLength(2));
      expect(store.subjects, hasLength(2));
      expect(store.memos, hasLength(1));
    });

    test('이름이 같은 과목은 한 과목으로 합치고, 백업 기록은 이 폰의 과목을 가리킨다', () {
      final store = StudyStore();
      final mine = store.addSubject('수학')!;
      final backup = parseBackup(
        _backupText(
          subjects: const [
            Subject(id: 'old-math', name: ' 수학 ', colorIndex: 3),
            Subject(id: 'old-eng', name: '영어', colorIndex: 4),
          ],
          records: [
            _record(
              'r1',
              DateTime(2026, 11, 9, 20),
              subjectId: 'old-math',
              subjectName: '수학',
            ),
            _record(
              'r2',
              DateTime(2026, 11, 10, 20),
              subjectId: 'old-eng',
              subjectName: '영어',
            ),
          ],
        ),
      );

      final result = store.mergeBackup(backup);

      expect(result.subjects, 1); // 영어만 새로 생긴다
      expect(result.alreadyHad, 1); // 수학은 이미 있다
      expect([for (final s in store.subjects) s.name], ['수학', '영어']);
      expect(store.subjects.last.id, 'old-eng');
      expect(store.subjects.last.colorIndex, 4);
      expect(store.records.firstWhere((r) => r.id == 'r1').subjectId, mine.id);
      expect(
        store.subjectNameOf(store.records.firstWhere((r) => r.id == 'r1')),
        '수학',
      );
      expect(
        store.records.firstWhere((r) => r.id == 'r2').subjectId,
        'old-eng',
      );
    });

    test('대소문자만 다른 과목 이름도 같은 과목으로 본다', () {
      final store = StudyStore();
      store.addSubject('Math');
      final result = store.mergeBackup(
        parseBackup(
          _backupText(
            subjects: const [Subject(id: 'x', name: 'math')],
          ),
        ),
      );
      expect(result.subjects, 0);
      expect(store.subjects, hasLength(1));
    });

    test('파일 안에서 번호나 이름이 겹치면 하나만 더한다', () {
      final store = StudyStore();
      final result = store.mergeBackup(
        parseBackup(
          _backupText(
            subjects: const [
              Subject(id: 'a', name: '국어'),
              Subject(id: 'b', name: '국어'),
            ],
            records: [
              _record('dup', DateTime(2026, 11, 9, 20), subjectId: 'b'),
              _record('dup', DateTime(2026, 11, 9, 20), subjectId: 'b'),
            ],
            memos: [
              _memo('m', DateTime(2026, 11, 9, 21)),
              _memo('m', DateTime(2026, 11, 9, 21)),
            ],
          ),
        ),
      );

      expect(result.subjects, 1);
      expect(result.records, 1);
      expect(result.memos, 1);
      expect(store.records.single.subjectId, 'a'); // 같은 이름의 b 는 a 로 모인다
    });

    test('질문 메모는 번호로 합치고 적은 세션 번호를 그대로 둔다', () {
      final store = StudyStore();
      store.addMemo('이미 있는 메모');
      final existing = store.memos.single;
      final result = store.mergeBackup(
        parseBackup(
          _backupText(
            memos: [
              StudyMemo(
                id: existing.id,
                text: '다른 글',
                createdAt: DateTime(2026, 11, 1),
              ),
              _memo('new', DateTime(2026, 11, 2), sessionId: 'r1'),
            ],
          ),
        ),
      );

      expect(result.memos, 1);
      expect(result.alreadyHad, 1);
      expect(store.memos, hasLength(2));
      expect(
        store.memos.firstWhere((m) => m.id == existing.id).text,
        '이미 있는 메모',
      );
      expect(store.memos.firstWhere((m) => m.id == 'new').sessionId, 'r1');
    });

    test('미리 보기는 아무것도 바꾸지 않고, 합친 결과와 같은 숫자를 알려 준다', () {
      final backup = parseBackup(_filledStore().exportBackup());
      final store = StudyStore();
      var notified = 0;
      store.addListener(() => notified++);

      final preview = store.previewMerge(backup);

      expect(notified, 0);
      expect(store.records, isEmpty);
      final merged = store.mergeBackup(backup);
      expect(
        [preview.records, preview.subjects, preview.memos, preview.alreadyHad],
        [merged.records, merged.subjects, merged.memos, merged.alreadyHad],
      );
    });

    test('설정과 진행 중인 세션은 건드리지 않는다', () {
      final store = StudyStore();
      store.updateSettings(
        const AppSettings(defaultGoalMinutes: 50, nudgeLevel: NudgeLevel.off),
      );
      store.saveActiveSession({'id': 'running'});

      store.mergeBackup(parseBackup(_filledStore().exportBackup()));

      expect(store.settings.defaultGoalMinutes, 50);
      expect(store.settings.nudgeLevel, NudgeLevel.off);
      expect(store.activeSession, {'id': 'running'});
    });

    test('합친 내용은 저장되어 앱을 다시 열어도 남아 있다', () async {
      final prefs = await SharedPreferences.getInstance();
      final store = StudyStore(prefs);

      store.mergeBackup(parseBackup(_filledStore().exportBackup()));
      await store.saved;

      final reopened = StudyStore(await SharedPreferences.getInstance());
      expect(reopened.records, hasLength(2));
      expect(reopened.subjects, hasLength(2));
      expect(reopened.memos, hasLength(1));
    });
  });

  group('설정 화면: 백업', () {
    Future<_FakeBackup> pumpSettings(
      WidgetTester tester,
      StudyStore store, {
      bool withScope = true,
    }) async {
      final backup = _FakeBackup();
      tester.view.physicalSize = const Size(800, 2800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final page = MaterialApp(home: SettingsPage(store: store));
      await tester.pumpWidget(
        withScope ? BackupScope(platform: backup, child: page) : page,
      );
      await tester.pumpAndSettle();
      return backup;
    }

    Finder dialogText(String text) => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(text),
    );

    testWidgets('백업 통로가 없으면 내보내기·불러오기 버튼이 보이지 않는다', (tester) async {
      await pumpSettings(tester, StudyStore(), withScope: false);

      expect(find.text('백업 파일 내보내기'), findsNothing);
      expect(find.text('백업 파일 불러오기'), findsNothing);
      expect(find.text('기록 모두 지우기'), findsOneWidget);
    });

    testWidgets('내보내기: 파일 이름과 내용을 저장하고 몇 개가 들어 있는지 알려 준다', (tester) async {
      final store = _filledStore();
      final backup = await pumpSettings(tester, store);

      await tester.tap(find.text('백업 파일 내보내기'));
      await tester.pumpAndSettle();

      expect(backup.saved, hasLength(1));
      expect(
        backup.saved.single.name,
        matches(
          RegExp(r'^focus_recovery_backup_\d{4}-\d{2}-\d{2}_\d{4}\.json$'),
        ),
      );
      final contents = parseBackupBytes(backup.saved.single.bytes);
      expect({for (final r in contents.records) r.id}, {'r1', 'r2'});
      expect(
        find.textContaining('백업 파일을 저장했어요. 기록 2개, 과목 2개, 질문 메모 1개'),
        findsOneWidget,
      );
    });

    testWidgets('내보낼 기록이 없으면 저장 창을 열지 않고 알려 준다', (tester) async {
      final backup = await pumpSettings(tester, StudyStore());

      await tester.tap(find.text('백업 파일 내보내기'));
      await tester.pumpAndSettle();

      expect(backup.saved, isEmpty);
      expect(find.text('내보낼 기록이 아직 없어요.'), findsOneWidget);
    });

    testWidgets('저장 창을 그냥 닫으면 아무 안내도 하지 않는다', (tester) async {
      final backup = await pumpSettings(tester, _filledStore());
      backup.saveResult = false;

      await tester.tap(find.text('백업 파일 내보내기'));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('저장하지 못하면 이유를 알려 준다', (tester) async {
      final backup = await pumpSettings(tester, _filledStore());
      backup.saveError = StateError('디스크가 가득 참');

      await tester.tap(find.text('백업 파일 내보내기'));
      await tester.pumpAndSettle();

      expect(find.textContaining('저장하지 못했어요'), findsOneWidget);
      expect(find.textContaining('저장했어요.'), findsNothing);
    });

    testWidgets('불러오기: 더해질 개수를 보여 주고, 확인하면 합친다', (tester) async {
      final store = StudyStore();
      final backup = await pumpSettings(tester, store);
      backup.pick = _bytes(
        _filledStore().exportBackup(now: DateTime(2026, 11, 20, 9, 30)),
      );

      await tester.tap(find.text('백업 파일 불러오기'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.textContaining('기록 2개, 과목 2개, 질문 메모 1개를 더해요'),
        findsOneWidget,
      );
      expect(find.textContaining('이 폰에 이미 있는 것은 그대로 둬요'), findsOneWidget);
      expect(find.textContaining('2026-11-20 09:30'), findsOneWidget);
      // 확인하기 전에는 아무것도 바뀌지 않는다.
      expect(store.records, isEmpty);

      await tester.tap(dialogText('불러오기'));
      await tester.pumpAndSettle();

      expect(store.records, hasLength(2));
      expect(store.subjects, hasLength(2));
      expect(store.memos, hasLength(1));
      expect(find.text('기록 2개, 과목 2개, 질문 메모 1개를 더했어요.'), findsOneWidget);
    });

    testWidgets('불러오기를 취소하면 아무것도 바뀌지 않는다', (tester) async {
      final store = StudyStore();
      final backup = await pumpSettings(tester, store);
      backup.pick = _bytes(_filledStore().exportBackup());

      await tester.tap(find.text('백업 파일 불러오기'));
      await tester.pumpAndSettle();
      await tester.tap(dialogText('취소'));
      await tester.pumpAndSettle();

      expect(store.records, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('파일 고르는 창을 그냥 닫으면 아무 일도 없다', (tester) async {
      final store = StudyStore();
      final backup = await pumpSettings(tester, store);
      backup.pick = null;

      await tester.tap(find.text('백업 파일 불러오기'));
      await tester.pumpAndSettle();

      expect(backup.pickCalls, 1);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('백업 파일이 아니면 대화창 없이 알려 준다', (tester) async {
      final store = _filledStore();
      final backup = await pumpSettings(tester, store);
      backup.pick = _bytes('{"hello": "world"}');

      await tester.tap(find.text('백업 파일 불러오기'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('백업 파일이 아닌 것 같아요'), findsOneWidget);
      expect(store.records, hasLength(2));
    });

    testWidgets('이미 모두 있으면 더할 게 없다고 알려 준다', (tester) async {
      final store = _filledStore();
      final backup = await pumpSettings(tester, store);
      backup.pick = _bytes(store.exportBackup());

      await tester.tap(find.text('백업 파일 불러오기'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('더할 게 없어요'), findsOneWidget);
    });

    testWidgets('기록이 하나도 없는 백업 파일은 그렇게 알려 준다', (tester) async {
      final backup = await pumpSettings(tester, StudyStore());
      backup.pick = _bytes(_backupText());

      await tester.tap(find.text('백업 파일 불러오기'));
      await tester.pumpAndSettle();

      expect(find.text('이 백업 파일에는 기록이 없어요.'), findsOneWidget);
    });

    testWidgets('깨져서 읽을 수 없는 항목이 있으면 대화창에 몇 개인지 보여 준다', (tester) async {
      final store = StudyStore();
      final backup = await pumpSettings(tester, store);
      final json =
          jsonDecode(_filledStore().exportBackup()) as Map<String, dynamic>;
      (json['records'] as List).add({'id': 'broken'});
      backup.pick = _bytes(jsonEncode(json));

      await tester.tap(find.text('백업 파일 불러오기'));
      await tester.pumpAndSettle();

      expect(find.textContaining('읽을 수 없는 항목 1개는 건너뛰어요'), findsOneWidget);
    });

    testWidgets('파일을 읽다가 문제가 생기면 다시 해 보라고 안내한다', (tester) async {
      final backup = await pumpSettings(tester, StudyStore());
      backup.pickError = StateError('권한이 없음');

      await tester.tap(find.text('백업 파일 불러오기'));
      await tester.pumpAndSettle();

      expect(find.textContaining('파일을 읽지 못했어요'), findsOneWidget);
    });
  });
}

/// 폰의 파일 창 대신 쓰는 가짜. 저장한 파일을 기억하고, 고를 파일은 미리 정해 둔다.
class _FakeBackup implements BackupPlatform {
  final saved = <({String name, Uint8List bytes})>[];
  bool saveResult = true;
  Object? saveError;
  Uint8List? pick;
  Object? pickError;
  int pickCalls = 0;

  @override
  Future<bool> saveFile({
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (saveError != null) throw saveError!;
    saved.add((name: fileName, bytes: bytes));
    return saveResult;
  }

  @override
  Future<Uint8List?> pickFile() async {
    pickCalls++;
    if (pickError != null) throw pickError!;
    return pick;
  }
}
