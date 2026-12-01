// 탭 구조와 새 기능(기록·통계·과목·메모·포모도로·설정) 화면 그림을 만든다.
// 앱 코드는 그대로 쓰고, 가짜 시계와 예시 기록으로 상태만 만든다.
//
//   SCREENSHOT_DIR=<저장할 폴더> flutter test tool/screenshots_features_test.dart
//
// 실제 폰에서 찍은 화면이 아니라 PC에서 그린 화면이다.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:f_gmt_main/data/study_store.dart';
import 'package:f_gmt_main/models/app_settings.dart';
import 'package:f_gmt_main/models/break_span.dart';
import 'package:f_gmt_main/models/distraction_log.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/models/study_record.dart';
import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/ui/app_theme.dart';
import 'package:f_gmt_main/ui/home_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _outDir = Platform.environment['SCREENSHOT_DIR'] ?? 'docs/pdf/img';
const _family = 'Malgun';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    loader.addFont(
      Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
    );
  }
  await loader.load();
}

DateTime _day(int daysAgo, int hour, [int minute = 0]) =>
    DateTime(2026, 11, 9 - daysAgo, hour, minute);

StudyRecord _record(
  String id,
  DateTime start,
  int minutes, {
  List<(int, int, DistractionReason)> away = const [],
  int breakMinutes = 0,
  String? subjectId,
  String? subjectName,
  int goalMinutes = 0,
}) {
  return StudyRecord(
    id: id,
    startedAt: start,
    endedAt: start.add(Duration(minutes: minutes)),
    goal: goalMinutes == 0 ? null : Duration(minutes: goalMinutes),
    logs: [
      for (final (at, length, reason) in away)
        DistractionLog(
          leftAt: start.add(Duration(minutes: at)),
          returnedAt: start.add(Duration(minutes: at, seconds: length)),
        )..reason = reason,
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
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? r'C:\flutter';
  final key = GlobalKey();
  late DateTime clock;
  late FocusSession session;
  late StudyStore store;

  /// 한 주 남짓 공부한 학생의 예시 기록.
  void seed() {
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
        _day(0, 19),
        75,
        away: [(18, 150, sf), (41, 80, sf), (62, 200, st)],
        breakMinutes: 5,
        subjectId: math.id,
        subjectName: '수학',
        goalMinutes: 60,
      ),
      _record(
        'r2',
        _day(0, 16, 30),
        45,
        away: [(12, 60, ms)],
        subjectId: eng.id,
        subjectName: '영어',
        goalMinutes: 40,
      ),
      _record(
        'r3',
        _day(1, 21),
        90,
        away: [(20, 120, sf), (38, 90, sf), (55, 60, study), (70, 300, sf)],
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
        away: [(15, 100, ms), (35, 70, sf)],
        subjectId: coding.id,
        subjectName: '코딩',
      ),
      _record(
        'r6',
        _day(3, 22),
        80,
        away: [(10, 180, sf), (30, 150, sf), (52, 120, ms)],
        breakMinutes: 5,
        subjectId: math.id,
        subjectName: '수학',
      ),
      _record('r7', _day(4, 19), 55, away: [(25, 90, st)]),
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
        away: [(14, 140, sf), (44, 110, sf)],
        subjectId: korean.id,
        subjectName: '국어',
      ),
      _record(
        'r10',
        _day(9, 20),
        70,
        away: [(22, 130, sf)],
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
  }

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 780),
    bool dark = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(fontFamily: _family),
          darkTheme: AppTheme.dark(fontFamily: _family),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: HomeShell(
            store: store,
            session: session,
            now: () => DateTime(2026, 11, 9, 22),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(_outDir).createSync(recursive: true);
      File('$_outDir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
  }

  setUpAll(() async {
    await _loadFont(_family, [
      r'C:\Windows\Fonts\malgun.ttf',
      r'C:\Windows\Fonts\malgunbd.ttf',
    ]);
    await _loadFont('MaterialIcons', [
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
  });

  setUp(() {
    clock = DateTime(2026, 11, 9, 20);
    session = FocusSession(now: () => clock);
    store = StudyStore();
    seed();
  });

  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
        .resetPhysicalSize();
  });

  for (final dark in [false, true]) {
    final suffix = dark ? '_dark' : '';

    testWidgets('타이머(시작 전) ${dark ? '다크' : '라이트'}', (tester) async {
      await open(tester, size: const Size(360, 900), dark: dark);
      await shot(tester, 'f1_timer_idle$suffix');
      await close(tester);
    });

    testWidgets('타이머(포모도로 진행 중) ${dark ? '다크' : '라이트'}', (tester) async {
      await open(tester, size: const Size(360, 900), dark: dark);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      clock = clock.add(const Duration(minutes: 11, seconds: 20));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      await shot(tester, 'f2_timer_pomodoro$suffix');
      await tester.tap(find.widgetWithText(OutlinedButton, '종료'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('종료'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('닫기'));
      await tester.pumpAndSettle();
      await close(tester);
    });

    testWidgets('기록 탭 ${dark ? '다크' : '라이트'}', (tester) async {
      await open(tester, size: const Size(360, 1200), dark: dark);
      await tab(tester, '기록');
      await shot(tester, 'f3_records$suffix');
      await tester.tap(find.textContaining('질문 메모'));
      await tester.pumpAndSettle();
      await shot(tester, 'f4_memos$suffix');
      await close(tester);
    });

    testWidgets('기록 상세 ${dark ? '다크' : '라이트'}', (tester) async {
      await open(tester, size: const Size(360, 1700), dark: dark);
      await tab(tester, '기록');
      await tester.tap(find.text('19:00 – 20:15'));
      await tester.pumpAndSettle();
      await shot(tester, 'f5_detail$suffix');
      await close(tester);
    });

    testWidgets('통계 탭 ${dark ? '다크' : '라이트'}', (tester) async {
      await open(tester, size: const Size(360, 1500), dark: dark);
      await tab(tester, '통계');
      await shot(tester, 'f6_stats_week$suffix');
      await close(tester);
    });

    testWidgets('설정 ${dark ? '다크' : '라이트'}', (tester) async {
      await open(tester, size: const Size(360, 1500), dark: dark);
      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();
      await shot(tester, 'f7_settings$suffix');
      await close(tester);
    });
  }

  testWidgets('통계 최근 30일 / 오늘', (tester) async {
    await open(tester, size: const Size(360, 1500));
    await tab(tester, '통계');
    await tester.tap(find.text('최근 30일'));
    await tester.pumpAndSettle();
    await shot(tester, 'f8_stats_month');
    await tester.tap(find.text('오늘'));
    await tester.pumpAndSettle();
    await shot(tester, 'f9_stats_today');
    await close(tester);
  });

  testWidgets('빈 상태(기록 없음)', (tester) async {
    store = StudyStore();
    await open(tester, size: const Size(360, 780));
    await tab(tester, '기록');
    await shot(tester, 'f10_records_empty');
    await tab(tester, '통계');
    await shot(tester, 'f11_stats_empty');
    await close(tester);
  });
}
