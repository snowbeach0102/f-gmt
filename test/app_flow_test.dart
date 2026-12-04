import 'dart:async';

import 'package:f_gmt_main/data/study_store.dart';
import 'package:f_gmt_main/models/app_settings.dart';
import 'package:f_gmt_main/models/break_span.dart';
import 'package:f_gmt_main/models/distraction_log.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/models/study_record.dart';
import 'package:f_gmt_main/platform/screen_events.dart';
import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/ui/app_theme.dart';
import 'package:f_gmt_main/ui/home_shell.dart';
import 'package:f_gmt_main/ui/mission_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 하단 탭 막대 안의 글자만 찾는다. 같은 글자가 앱바에도 있어서 구분이 필요하다.
Finder _tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Finder _dialogText(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

/// 대화창 안의 입력칸만 찾는다. 타이머 화면에도 "이번에 할 일" 입력칸이 있어서 구분이 필요하다.
Finder get _dialogField =>
    find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));

StudyRecord _record(
  String id,
  DateTime start,
  int minutes, {
  List<DistractionReason> reasons = const [],
  String? subjectId,
  String? subjectName,
  int breakMinutes = 0,
}) {
  return StudyRecord(
    id: id,
    startedAt: start,
    endedAt: start.add(Duration(minutes: minutes)),
    logs: [
      for (var i = 0; i < reasons.length; i++)
        DistractionLog(
          leftAt: start.add(Duration(minutes: 5 + i * 10)),
          returnedAt: start.add(Duration(minutes: 7 + i * 10)),
        )..reason = reasons[i],
    ],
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
  late DateTime clock;
  late FocusSession session;
  late StudyStore store;

  /// 통계가 "오늘"로 삼는 시각. 세션용 가짜 시계와는 따로 고정한다.
  final statsNow = DateTime(2026, 11, 9, 22);

  setUp(() {
    clock = DateTime(2026, 11, 9, 20);
    session = FocusSession(now: () => clock);
    store = StudyStore();
  });

  Future<void> pumpShell(
    WidgetTester tester, {
    Size size = const Size(800, 1600),
    ThemeMode mode = ThemeMode.light,
    Stream<ScreenEvent>? screenEvents,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: mode,
        home: HomeShell(
          store: store,
          session: session,
          now: () => statsNow,
          screenEvents: screenEvents,
        ),
      ),
    );
  }

  Future<void> goToTab(WidgetTester tester, String label) async {
    await tester.tap(_tab(label));
    await tester.pumpAndSettle();
  }

  Future<void> endSession(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(OutlinedButton, '종료'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogText('종료'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
  }

  /// 앱을 잠깐 벗어났다 돌아온 뒤 사유를 고른다.
  Future<void> leaveAndPick(WidgetTester tester, String reasonLabel) async {
    clock = clock.add(const Duration(minutes: 5));
    session.onLifecycle(AppLifecycleState.inactive);
    session.onLifecycle(AppLifecycleState.paused);
    clock = clock.add(const Duration(minutes: 1));
    session.onLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tester.tap(find.text(reasonLabel));
    await tester.pumpAndSettle();
  }

  testWidgets('시트가 열린 사이 다시 이탈해도 시트는 한 번만 뜨고 새 이탈은 미선택으로 남는다', (
    tester,
  ) async {
    const sheetTitle = '방금 이탈은 어떤 이유였나요?';
    await pumpShell(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();

    void leaveAndReturn() {
      clock = clock.add(const Duration(minutes: 5));
      session.onLifecycle(AppLifecycleState.inactive);
      session.onLifecycle(AppLifecycleState.paused);
      clock = clock.add(const Duration(minutes: 1));
      session.onLifecycle(AppLifecycleState.resumed);
    }

    leaveAndReturn(); // 이탈 A
    await tester.pumpAndSettle();
    expect(find.text(sheetTitle), findsOneWidget);

    leaveAndReturn(); // 시트가 열린 채로 이탈 B
    await tester.pumpAndSettle();
    expect(find.text(sheetTitle), findsOneWidget);

    await tester.tap(find.text('숏폼·SNS'));
    await tester.pumpAndSettle();

    expect(find.text(sheetTitle), findsNothing);
    expect(session.logs, hasLength(2));
    expect(session.logs[0].reason, DistractionReason.shortForm);
    expect(session.logs[1].reason, DistractionReason.unselected);
    expect(session.awaitingReason, isNull);
  });

  group('복귀 미션 (화면)', () {
    const goal = '수학 3단원 풀기';
    const sheetTitle = '방금 이탈은 어떤 이유였나요?';

    Finder missionField() => find.descendant(
      of: find.byType(MissionPage),
      matching: find.byType(TextField),
    );

    /// 이번에 할 일을 적고 시작해서, 앱을 떠난 지 3분이 되어 미션이 시작된 상태까지 간다.
    Future<void> startMission(WidgetTester tester) async {
      session.setGoalText(goal);
      await pumpShell(tester);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();

      session.onLifecycle(AppLifecycleState.inactive);
      session.onLifecycle(AppLifecycleState.paused);
      clock = clock.add(const Duration(minutes: 3));
      expect(session.beginMission(), isTrue);
      await tester.pump();

      // 앱이 스스로 앞으로 돌아온다.
      session.onLifecycle(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }

    testWidgets('문장을 따라 써야 닫히고, 미션을 마친 순간에 이탈이 끝나며 사유를 묻는다', (tester) async {
      await startMission(tester);

      expect(find.text('잠깐, 돌아올 시간이에요'), findsOneWidget);
      expect(find.text(goal), findsOneWidget);
      // 앱이 앞으로 왔어도 이탈은 아직 닫히지 않았고 사유도 묻지 않는다.
      expect(session.logs, isEmpty);
      expect(find.text(sheetTitle), findsNothing);
      final done = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '돌아왔어요'),
      );
      expect(done.onPressed, isNull);

      // 띄어쓰기와 대소문자는 무시한다. 아직 덜 썼으면 열리지 않는다.
      await tester.enterText(missionField(), '수학 3단원');
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, '돌아왔어요')).onPressed,
        isNull,
      );
      await tester.enterText(missionField(), ' 수학3단원  풀기 ');
      await tester.pump();

      clock = clock.add(const Duration(seconds: 20));
      await tester.tap(find.text('돌아왔어요'));
      await tester.pumpAndSettle();

      expect(find.text('잠깐, 돌아올 시간이에요'), findsNothing);
      expect(session.logs.single.duration, const Duration(minutes: 3, seconds: 20));
      expect(session.logs.single.missionDone, isTrue);
      expect(find.text(sheetTitle), findsOneWidget);

      await tester.tap(find.text('숏폼·SNS'));
      await tester.pumpAndSettle();
      expect(session.logs.single.reason, DistractionReason.shortForm);
    });

    testWidgets('건너뛰기는 10초 뒤에 나타나고, 건너뛰면 미션은 안 한 것으로 남는다', (tester) async {
      await startMission(tester);

      expect(find.text('지금은 건너뛸게요'), findsNothing);
      await tester.pump(const Duration(seconds: 9));
      expect(find.text('지금은 건너뛸게요'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('지금은 건너뛸게요'), findsOneWidget);

      await tester.tap(find.text('지금은 건너뛸게요'));
      await tester.pumpAndSettle();

      expect(find.text('잠깐, 돌아올 시간이에요'), findsNothing);
      expect(session.logs.single.missionDone, isFalse);
      expect(find.text(sheetTitle), findsOneWidget);
    });

    /// 진짜 앱처럼 생명주기를 순서대로 알린다. 화면도 이 신호를 따라 그려지거나 멈춘다.
    Future<void> lifecycle(
      WidgetTester tester,
      List<AppLifecycleState> states,
    ) async {
      for (final state in states) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pumpAndSettle();
      }
    }

    /// 앱이 화면 밖에 있을 때 미션을 시작하고, 창이 초점을 받기 직전(inactive)까지 간다.
    Future<void> openMissionWhileAway(WidgetTester tester) async {
      session.setGoalText(goal);
      await pumpShell(tester);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();

      await lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
      clock = clock.add(const Duration(minutes: 3));
      expect(session.beginMission(), isTrue);
      await tester.pump();

      await lifecycle(tester, [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
      ]);
      expect(find.byType(MissionPage), findsOneWidget);
    }

    testWidgets('화면 밖에서 띄운 미션 화면은 앱이 앞으로 온 뒤 잠시 있다가 키보드를 부른다', (tester) async {
      await openMissionWhileAway(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      // 폰에서는 창이 초점을 받는 순간 안드로이드가 키보드를 숨긴다.
      tester.testTextInput.hide();

      // 바로 부르면 숨기기와 겹치므로 0.3초가 되기 전에는 부르지 않아야 한다.
      await tester.pump(const Duration(milliseconds: 299));
      expect(tester.testTextInput.isVisible, isFalse);

      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('미션 화면 위에 다른 창이 떠 있으면 키보드를 다시 부르지 않는다', (tester) async {
      await openMissionWhileAway(tester);
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(MissionPage)),
          builder: (_) => const AlertDialog(content: Text('위에 뜬 창')),
        ),
      );
      await tester.pumpAndSettle();
      tester.testTextInput.hide();

      await lifecycle(tester, [AppLifecycleState.resumed]);
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('뒤로 가기로는 미션 화면이 닫히지 않는다', (tester) async {
      await startMission(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('잠깐, 돌아올 시간이에요'), findsOneWidget);
      expect(session.logs, isEmpty);
    });

    testWidgets('앱이 화면 밖에 있을 때 미션이 시작돼도, 사용자가 돌아오면 미션 화면이 보인다', (tester) async {
      session.setGoalText(goal);
      await pumpShell(tester);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      session.onLifecycle(AppLifecycleState.paused);
      clock = clock.add(const Duration(minutes: 3));
      session.beginMission();
      await tester.pump();

      // 5분 뒤에 사용자가 직접 돌아온다.
      clock = clock.add(const Duration(minutes: 5));
      session.onLifecycle(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.text('잠깐, 돌아올 시간이에요'), findsOneWidget);
      await tester.enterText(missionField(), goal);
      await tester.pump();
      await tester.tap(find.text('돌아왔어요'));
      await tester.pumpAndSettle();

      expect(session.logs.single.duration, const Duration(minutes: 8));
    });
  });

  group('화면 꺼짐 (화면)', () {
    testWidgets('앱을 보다가 화면이 꺼지면 이탈 기록도 사유 시트도 없다', (tester) async {
      final screen = StreamController<ScreenEvent>.broadcast();
      addTearDown(screen.close);
      await pumpShell(tester, screenEvents: screen.stream);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();

      screen.add(ScreenEvent.off);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      clock = clock.add(const Duration(minutes: 10));
      screen.add(ScreenEvent.present);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(session.logs, isEmpty);
      expect(find.text('방금 이탈은 어떤 이유였나요?'), findsNothing);
      expect(session.isRunning, isTrue);
    });

    testWidgets('화면이 꺼지면서 버려진 이탈 후보는 저장된 스냅샷에도 남지 않는다', (tester) async {
      final screen = StreamController<ScreenEvent>.broadcast();
      addTearDown(screen.close);
      await pumpShell(tester, screenEvents: screen.stream);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();

      // 생명주기가 먼저 와서 스냅샷에 떠난 시각이 들어간 뒤, 화면 꺼짐 신호가 온다.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(store.activeSession!['openLeftAt'], isNotNull);
      screen.add(ScreenEvent.off);
      await tester.pump();

      expect(store.activeSession!['openLeftAt'], isNull);
    });
  });

  group('진행 중 세션 저장·복구 (화면)', () {
    const sheetTitle = '방금 이탈은 어떤 이유였나요?';

    testWidgets('시작하면 스냅샷이 저장되고 종료하면 지워진다', (tester) async {
      await pumpShell(tester);
      expect(store.activeSession, isNull);

      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      expect(store.activeSession, isNotNull);
      expect(store.activeSession!['id'], session.id);

      await endSession(tester);
      expect(store.activeSession, isNull);
      expect(store.records, hasLength(1));
    });

    testWidgets('앱이 화면 밖으로 나가는 순간 떠난 시각이 저장된다', (tester) async {
      await pumpShell(tester);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      expect(store.activeSession!['openLeftAt'], isNull);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      expect(store.activeSession!['openLeftAt'], isNotNull);
    });

    testWidgets('꺼졌던 앱을 다시 열면 세션이 이어지고 꺼져 있던 시간의 사유를 묻는다', (tester) async {
      // 이전 실행: 공부 시작 후 앱을 떠난 채로 꺼짐.
      final before = FocusSession(now: () => clock);
      before.start();
      clock = clock.add(const Duration(minutes: 10));
      before.onLifecycle(AppLifecycleState.paused);
      store.saveActiveSession(before.toSnapshot()!);

      // 다시 실행: 20분 뒤에 앱을 연다.
      clock = clock.add(const Duration(minutes: 20));
      session = FocusSession(now: () => clock);
      await pumpShell(tester);
      await tester.pumpAndSettle();

      expect(session.isRunning, isTrue);
      expect(session.id, before.id);
      expect(session.logs, hasLength(1));
      expect(session.logs.single.duration, const Duration(minutes: 20));
      expect(find.text(sheetTitle), findsOneWidget);

      await tester.tap(find.text('숏폼·SNS'));
      await tester.pumpAndSettle();
      expect(session.logs.single.reason, DistractionReason.shortForm);
      expect(find.text(sheetTitle), findsNothing);
      expect(session.isRunning, isTrue);
    });

    testWidgets('3시간이 넘은 세션은 이어 가지 않고 기록으로 남긴다', (tester) async {
      final before = FocusSession(now: () => clock);
      before.start();
      clock = clock.add(const Duration(minutes: 45));
      store.saveActiveSession(before.toSnapshot()!);
      final savedAt = clock;

      clock = clock.add(const Duration(hours: 6));
      session = FocusSession(now: () => clock);
      await pumpShell(tester);
      await tester.pumpAndSettle();

      expect(session.isRunning, isFalse);
      expect(store.activeSession, isNull);
      expect(store.records, hasLength(1));
      expect(store.records.single.endedAt, savedAt);
      expect(store.records.single.elapsed, const Duration(minutes: 45));
    });
  });

  group('탭 구조', () {
    testWidgets('아래에 타이머·기록·통계 탭이 있고 설정은 톱니바퀴로 연다', (tester) async {
      await pumpShell(tester);

      for (final label in ['타이머', '기록', '통계']) {
        expect(_tab(label), findsOneWidget);
      }
      expect(find.byTooltip('설정'), findsOneWidget);
      expect(find.text('00:00:00'), findsOneWidget);

      await goToTab(tester, '기록');
      expect(find.text('아직 공부 기록이 없어요'), findsOneWidget);
      expect(find.byTooltip('설정'), findsOneWidget);

      await goToTab(tester, '통계');
      expect(find.text('최근 7일에는 기록이 없어요'), findsOneWidget);
      expect(find.byTooltip('설정'), findsOneWidget);
    });

    testWidgets('탭을 옮겨도 진행 중인 세션이 이어진다', (tester) async {
      await pumpShell(tester);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();

      await goToTab(tester, '통계');
      clock = clock.add(const Duration(minutes: 3));
      await goToTab(tester, '타이머');

      expect(session.isRunning, isTrue);
      expect(find.text('00:03:00'), findsOneWidget);
      expect(find.text('집중 중'), findsOneWidget);

      await endSession(tester);
    });
  });

  group('기록 저장과 기록 탭', () {
    testWidgets('공부를 끝내면 기록으로 저장되고 기록 탭에 나온다', (tester) async {
      await pumpShell(tester);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      clock = clock.add(const Duration(minutes: 25));
      await endSession(tester);

      expect(store.records, hasLength(1));
      expect(store.records.single.focusTime, const Duration(minutes: 25));

      await goToTab(tester, '기록');
      expect(find.text('25분'), findsWidgets);
      expect(find.text('확정 이탈 0회'), findsOneWidget);
      expect(find.text('20:00 – 20:25'), findsOneWidget);
    });

    testWidgets('기록을 누르면 상세 화면에서 요약과 흐름을 본다', (tester) async {
      store.upsertRecord(
        _record(
          'a',
          DateTime(2026, 11, 9, 20),
          60,
          reasons: [DistractionReason.shortForm, DistractionReason.messenger],
          breakMinutes: 5,
        ),
      );
      await pumpShell(tester);
      await goToTab(tester, '기록');
      await tester.tap(find.text('확정 이탈 2회'));
      await tester.pumpAndSettle();

      expect(find.text('이 세션의 흐름'), findsOneWidget);
      expect(find.text('55분 집중'), findsOneWidget);
      expect(find.text('이탈 기록 2건'), findsOneWidget);
      expect(find.text('평균 이탈 시간'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('날짜별로 묶고 그날 합계를 머리글에 적는다', (tester) async {
      store.upsertRecord(_record('a', DateTime(2026, 11, 9, 20), 60));
      store.upsertRecord(_record('b', DateTime(2026, 11, 9, 9), 30));
      store.upsertRecord(_record('c', DateTime(2026, 11, 8, 20), 45));
      await pumpShell(tester);
      await goToTab(tester, '기록');

      expect(find.text('오늘 · 11월 9일 (월)'), findsOneWidget);
      expect(find.text('1시간 30분 · 2회'), findsOneWidget);
      expect(find.text('11월 8일 (일)'), findsOneWidget);
      expect(find.text('45분 · 1회'), findsOneWidget);
    });

    testWidgets('상세 화면에서 기록을 삭제하면 목록에서도 사라진다', (tester) async {
      store.upsertRecord(_record('a', DateTime(2026, 11, 9, 20), 60));
      await pumpShell(tester);
      await goToTab(tester, '기록');
      await tester.tap(find.text('20:00 – 21:00'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('기록 삭제'));
      await tester.pumpAndSettle();
      expect(find.text('이 기록을 삭제할까요?'), findsOneWidget);
      await tester.tap(_dialogText('삭제'));
      await tester.pumpAndSettle();

      expect(store.records, isEmpty);
      expect(find.text('아직 공부 기록이 없어요'), findsOneWidget);
    });

    testWidgets('삭제를 취소하면 기록이 남는다', (tester) async {
      store.upsertRecord(_record('a', DateTime(2026, 11, 9, 20), 60));
      await pumpShell(tester);
      await goToTab(tester, '기록');
      await tester.tap(find.text('20:00 – 21:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('기록 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogText('취소'));
      await tester.pumpAndSettle();

      expect(store.records, hasLength(1));
    });

    testWidgets('상세 화면에서 이탈 사유와 과목을 바꿀 수 있다', (tester) async {
      final math = store.addSubject('수학')!;
      store.upsertRecord(
        _record(
          'a',
          DateTime(2026, 11, 9, 20),
          60,
          reasons: [DistractionReason.shortForm],
        ),
      );
      await pumpShell(tester);
      await goToTab(tester, '기록');
      await tester.tap(find.text('확정 이탈 1회'));
      await tester.pumpAndSettle();

      // 사유 변경
      await tester.ensureVisible(find.text('숏폼·SNS').last);
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(find.text('이탈 사유 변경'), findsOneWidget);
      await tester.tap(find.text('메신저·알림 확인'));
      await tester.pumpAndSettle();
      expect(
        store.records.single.logs.single.reason,
        DistractionReason.messenger,
      );

      // 과목 변경
      await tester.tap(find.widgetWithText(OutlinedButton, '과목 없음'));
      await tester.pumpAndSettle();
      expect(find.text('과목 바꾸기'), findsOneWidget);
      await tester.tap(find.text('수학').last);
      await tester.pumpAndSettle();
      expect(store.records.single.subjectId, math.id);
      expect(find.widgetWithText(OutlinedButton, '수학'), findsOneWidget);
    });
  });

  group('과목', () {
    testWidgets('과목을 만들어 고르고 공부하면 기록에 과목이 붙는다', (tester) async {
      await pumpShell(tester);
      expect(find.text('공부할 과목'), findsOneWidget);

      await tester.tap(find.text('과목 추가'));
      await tester.pumpAndSettle();
      await tester.enterText(_dialogField, '수학');
      await tester.tap(_dialogText('확인'));
      await tester.pumpAndSettle();

      expect(store.subjects.single.name, '수학');
      expect(session.subjectName, '수학');
      expect(find.widgetWithText(ChoiceChip, '수학'), findsOneWidget);

      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      clock = clock.add(const Duration(minutes: 10));
      await endSession(tester);

      expect(store.records.single.subjectName, '수학');
      expect(store.settings.lastSubjectId, store.subjects.single.id);

      await goToTab(tester, '기록');
      expect(find.text('수학'), findsOneWidget);
    });

    testWidgets('이미 있는 이름은 거절하고 대화창을 닫지 않는다', (tester) async {
      store.addSubject('영어');
      await pumpShell(tester);
      await tester.tap(find.text('과목 추가'));
      await tester.pumpAndSettle();
      await tester.enterText(_dialogField, ' 영어 ');
      await tester.tap(_dialogText('확인'));
      await tester.pumpAndSettle();

      expect(find.text('이미 있는 과목이에요'), findsOneWidget);
      expect(store.subjects, hasLength(1));
    });

    testWidgets('진행 중에는 과목을 바꿀 수 없고 마지막 과목이 미리 골라진다', (tester) async {
      final math = store.addSubject('수학')!;
      store.updateSettings(AppSettings(lastSubjectId: math.id));
      await pumpShell(tester);

      expect(session.subjectId, math.id);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();

      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, '수학'),
      );
      expect(chip.onSelected, isNull);
      expect(chip.selected, isTrue);
      await endSession(tester);
    });
  });

  group('막힌 질문 메모', () {
    testWidgets('공부 중에만 메모 버튼이 보이고 적은 질문이 기록 탭에 쌓인다', (tester) async {
      await pumpShell(tester);
      expect(find.text('막힌 질문 메모'), findsNothing);

      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      await tester.tap(find.text('막힌 질문 메모'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '이차함수 꼭짓점 공식');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(store.memos.single.text, '이차함수 꼭짓점 공식');
      expect(store.memos.single.sessionId, session.id);
      expect(find.textContaining('질문을 적어 뒀어요'), findsOneWidget);

      await endSession(tester);
      await goToTab(tester, '기록');
      await tester.tap(find.text('질문 메모 1'));
      await tester.pumpAndSettle();

      expect(find.text('아직 안 푼 질문 1개'), findsOneWidget);
      expect(find.text('이차함수 꼭짓점 공식'), findsOneWidget);

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(store.memos.single.resolved, isTrue);
      expect(find.text('질문을 모두 풀었어요'), findsOneWidget);
    });

    testWidgets('빈 메모는 저장되지 않는다', (tester) async {
      await pumpShell(tester);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      await tester.tap(find.text('막힌 질문 메모'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(store.memos, isEmpty);
      expect(find.text('막힌 질문 메모'), findsWidgets);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await endSession(tester);
    });

    testWidgets('질문을 지울 때는 확인을 거친다', (tester) async {
      final memo = store.addMemo('지울 질문')!;
      await pumpShell(tester);
      await goToTab(tester, '기록');
      await tester.tap(find.text('질문 메모 1'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('질문 지우기'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogText('취소'));
      await tester.pumpAndSettle();
      expect(store.memos, hasLength(1));

      await tester.tap(find.byTooltip('질문 지우기'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogText('지우기'));
      await tester.pumpAndSettle();
      expect(store.memos.where((m) => m.id == memo.id), isEmpty);
      expect(find.text('적어 둔 질문이 없어요'), findsOneWidget);
    });
  });

  group('끝난 세션을 타이머 탭에서 고칠 때', () {
    Future<void> studyOnceWithAway(WidgetTester tester) async {
      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      await leaveAndPick(tester, '숏폼·SNS');
      await endSession(tester);
    }

    testWidgets('사유를 바꾸면 저장된 기록에도 반영된다', (tester) async {
      await pumpShell(tester);
      await studyOnceWithAway(tester);
      expect(
        store.records.single.logs.single.reason,
        DistractionReason.shortForm,
      );

      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('메신저·알림 확인'));
      await tester.pumpAndSettle();

      expect(
        store.records.single.logs.single.reason,
        DistractionReason.messenger,
      );
    });

    testWidgets('이탈 기록을 지우면 저장된 기록에서도 빠진다', (tester) async {
      await pumpShell(tester);
      await studyOnceWithAway(tester);

      await tester.tap(find.byTooltip('삭제'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogText('삭제'));
      await tester.pumpAndSettle();

      expect(store.records.single.logs, isEmpty);
    });

    testWidgets('기록 탭에서 지운 세션은 타이머 탭에서 고쳐도 되살아나지 않는다', (tester) async {
      await pumpShell(tester);
      await studyOnceWithAway(tester);
      store.deleteRecord(session.id!);

      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('메신저·알림 확인'));
      await tester.pumpAndSettle();

      expect(store.records, isEmpty);
    });

    testWidgets('끝난 뒤에 과목·목표 칩을 눌러도 저장된 기록은 그대로다', (tester) async {
      final math = store.addSubject('수학')!;
      final eng = store.addSubject('영어')!;
      await pumpShell(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, '수학'));
      await tester.pump();
      await tester.tap(find.text('25분'));
      await tester.pump();
      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      clock = clock.add(const Duration(minutes: 30));
      await endSession(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, '영어'));
      await tester.pump();
      await tester.tap(find.text('60분'));
      await tester.pump();
      store.upsertRecord(session.toRecord()!); // 같은 세션을 다시 저장해도 처음 값이다.

      expect(session.subjectId, eng.id);
      expect(store.records.single.subjectId, math.id);
      expect(store.records.single.goal, const Duration(minutes: 25));
    });
  });

  group('포모도로와 설정', () {
    testWidgets('설정에서 포모도로를 켜면 집중이 차면 자동으로 쉬고 다시 시작한다', (tester) async {
      store.updateSettings(
        const AppSettings(
          pomodoroEnabled: true,
          pomodoroFocusMinutes: 25,
          pomodoroRestMinutes: 5,
        ),
      );
      await pumpShell(tester);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();

      expect(find.text('집중 1번째 · 25분'), findsOneWidget);
      expect(find.text('00:25:00'), findsOneWidget);

      clock = clock.add(const Duration(minutes: 25));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(session.isAutoBreak, isTrue);
      expect(find.textContaining('5분 쉬어요'), findsOneWidget);
      expect(find.textContaining('쉬는 시간'), findsOneWidget);

      clock = clock.add(const Duration(minutes: 5));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(session.isOnBreak, isFalse);
      expect(session.cycleNumber, 2);
      expect(find.text('집중 2번째 · 25분'), findsOneWidget);

      await endSession(tester);
      expect(store.records.single.breakTotal, const Duration(minutes: 5));
    });

    testWidgets('휴식 최대 시간을 넘으면 자동으로 끝난다', (tester) async {
      store.updateSettings(const AppSettings(maxBreakMinutes: 5));
      await pumpShell(tester);
      await tester.tap(find.text('공부 시작'));
      await tester.pump();
      await tester.tap(find.text('휴식 시작'));
      await tester.pump();
      expect(session.isOnBreak, isTrue);

      clock = clock.add(const Duration(minutes: 5));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(session.isOnBreak, isFalse);
      expect(find.textContaining('자동으로 끝냈어요'), findsOneWidget);
      await endSession(tester);
    });

    testWidgets('기본 목표 시간이 있으면 앱을 열 때 미리 골라져 있다', (tester) async {
      store.updateSettings(const AppSettings(defaultGoalMinutes: 40));
      await pumpShell(tester);

      expect(session.goal, const Duration(minutes: 40));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('설정 화면에서 값을 바꾸면 저장소에 반영된다', (tester) async {
      await pumpShell(tester, size: const Size(800, 2400));
      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();
      expect(find.text('설정'), findsWidgets);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(store.settings.pomodoroEnabled, isTrue);
      expect(find.text('집중 시간'), findsOneWidget);

      await tester.tap(find.text('50분'));
      await tester.pumpAndSettle();
      expect(store.settings.pomodoroFocusMinutes, 50);

      await tester.tap(find.text('10분').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('어둡게'));
      await tester.pumpAndSettle();
      expect(store.settings.themeMode, ThemeMode.dark);
    });

    testWidgets('설정 화면에서 과목 이름을 바꾸고 지울 수 있다', (tester) async {
      final math = store.addSubject('수학')!;
      store.upsertRecord(
        _record(
          'a',
          DateTime(2026, 11, 9, 20),
          30,
          subjectId: math.id,
          subjectName: '수학',
        ),
      );
      await pumpShell(tester, size: const Size(800, 2400));
      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('수학 이름 바꾸기'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '미적분');
      await tester.tap(_dialogText('확인'));
      await tester.pumpAndSettle();
      expect(store.subjects.single.name, '미적분');

      await tester.tap(find.byTooltip('미적분 지우기'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogText('지우기'));
      await tester.pumpAndSettle();
      expect(store.subjects, isEmpty);
      // 이미 쌓인 기록에는 지운 과목 이름이 남는다.
      expect(store.subjectNameOf(store.records.single), '수학');
    });

    testWidgets('기록 모두 지우기는 확인 뒤에만 지운다', (tester) async {
      store.upsertRecord(_record('a', DateTime(2026, 11, 9, 20), 30));
      store.addMemo('질문');
      await pumpShell(tester, size: const Size(800, 2400));
      await tester.tap(find.byTooltip('설정'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('기록 모두 지우기'));
      await tester.pumpAndSettle();
      expect(find.textContaining('공부 기록 1개, 질문 메모 1개'), findsOneWidget);
      await tester.tap(_dialogText('취소'));
      await tester.pumpAndSettle();
      expect(store.records, hasLength(1));

      await tester.tap(find.text('기록 모두 지우기'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogText('모두 지우기'));
      await tester.pumpAndSettle();
      expect(store.records, isEmpty);
      expect(store.memos, isEmpty);
    });
  });

  group('통계 탭', () {
    void seed() {
      store.upsertRecord(
        _record(
          'a',
          DateTime(2026, 11, 9, 20),
          60,
          reasons: [
            DistractionReason.shortForm,
            DistractionReason.shortForm,
            DistractionReason.messenger,
          ],
        ),
      );
      store.upsertRecord(_record('b', DateTime(2026, 11, 8, 20), 30));
    }

    testWidgets('기간 안의 집중 시간과 이탈 습관을 보여 준다', (tester) async {
      seed();
      await pumpShell(tester);
      await goToTab(tester, '통계');

      expect(find.text('총 집중 시간'), findsOneWidget);
      expect(find.text('1시간 30분'), findsOneWidget);
      expect(find.text('2회'), findsOneWidget); // 공부 횟수
      expect(find.text('3회'), findsOneWidget); // 확정 이탈
      expect(find.text('하루별 집중 시간'), findsOneWidget);
      expect(find.text('이탈 이유'), findsOneWidget);
      expect(find.text('이탈이 잦은 시간대'), findsOneWidget);
      expect(find.textContaining('가장 많았던 이탈 이유: 숏폼·SNS (67%)'), findsOneWidget);
      expect(find.textContaining('기록만 본 참고용이에요'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('기간을 오늘로 바꾸면 그날 기록만 모으고 하루별 막대는 숨긴다', (tester) async {
      seed();
      await pumpShell(tester);
      await goToTab(tester, '통계');
      await tester.tap(find.text('오늘'));
      await tester.pumpAndSettle();

      expect(find.text('1시간 0분'), findsOneWidget);
      expect(find.text('하루별 집중 시간'), findsNothing);
      expect(find.textContaining('어제보다'), findsOneWidget);
    });

    testWidgets('이탈이 3번 미만이면 관찰 문장을 만들지 않는다', (tester) async {
      store.upsertRecord(
        _record(
          'a',
          DateTime(2026, 11, 9, 20),
          60,
          reasons: [DistractionReason.shortForm],
        ),
      );
      await pumpShell(tester);
      await goToTab(tester, '통계');

      expect(find.text('이렇게 보였어요'), findsNothing);
      expect(find.text('이탈 이유'), findsOneWidget);
    });

    testWidgets('과목을 고른 기록이 있으면 과목별 집중 시간이 나온다', (tester) async {
      final math = store.addSubject('수학')!;
      store.upsertRecord(
        _record(
          'a',
          DateTime(2026, 11, 9, 20),
          60,
          subjectId: math.id,
          subjectName: '수학',
        ),
      );
      store.upsertRecord(_record('b', DateTime(2026, 11, 9, 9), 20));
      await pumpShell(tester);
      await goToTab(tester, '통계');

      expect(find.text('과목별 집중 시간'), findsOneWidget);
      expect(find.text('수학'), findsOneWidget);
      expect(find.text('과목 없음'), findsOneWidget);
    });

    testWidgets('과목이 하나도 없으면 과목별 영역을 숨긴다', (tester) async {
      seed();
      await pumpShell(tester);
      await goToTab(tester, '통계');

      expect(find.text('과목별 집중 시간'), findsNothing);
    });
  });

  group('작은 폰 화면(360x640)', () {
    void seedAll() {
      final math = store.addSubject('수학')!;
      store.addSubject('영어');
      for (var d = 0; d < 9; d++) {
        store.upsertRecord(
          _record(
            'r$d',
            DateTime(2026, 11, 9 - d, 19),
            50 + d * 7,
            reasons: [
              DistractionReason.shortForm,
              DistractionReason.messenger,
              DistractionReason.studyApp,
              DistractionReason.unselected,
            ],
            subjectId: d.isEven ? math.id : null,
            subjectName: d.isEven ? '수학' : null,
            breakMinutes: 5,
          ),
        );
      }
      store.addMemo('아주 긴 질문 메모 ' * 8, subjectName: '수학');
    }

    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('세 탭과 설정이 넘치지 않는다 (${mode.name})', (tester) async {
        seedAll();
        await pumpShell(tester, size: const Size(360, 640), mode: mode);
        expect(tester.takeException(), isNull);

        await goToTab(tester, '기록');
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('질문 메모 1'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await goToTab(tester, '통계');
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('최근 30일'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('설정'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('기록 상세 화면도 넘치지 않는다', (tester) async {
      seedAll();
      await pumpShell(tester, size: const Size(360, 640));
      await goToTab(tester, '기록');
      // 가장 최근 기록(11월 9일 19:00, 50분)을 연다.
      await tester.tap(find.text('19:00 – 19:50'));
      await tester.pumpAndSettle();

      expect(find.text('이 세션의 흐름'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
