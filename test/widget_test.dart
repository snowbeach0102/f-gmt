import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/ui/focus_timer_page.dart';

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

/// 대화창 안의 입력칸만 찾는다. 타이머 화면에도 "이번에 할 일" 입력칸이 있어서 구분이 필요하다.
Finder get _dialogField =>
    find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));

Future<void> _endSession(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(OutlinedButton, '종료'));
  await tester.pumpAndSettle();
  await tester.tap(_dialogButton('종료'));
  await tester.pumpAndSettle();
}

/// 종료 직후 뜨는 세션 요약 창을 닫는다.
Future<void> _closeSummary(WidgetTester tester) async {
  await tester.tap(find.text('닫기'));
  await tester.pumpAndSettle();
}

void main() {
  late DateTime clock;
  late FocusSession session;

  Future<void> pumpPage(WidgetTester tester) async {
    // 목표 칩과 진행 링이 들어가 기본 테스트 화면(800x600)에는 목록이 들어가지 않는다.
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: FocusTimerPage(session: session)),
    );
  }

  /// 30초 동안 앱을 벗어났다 돌아온 상황을 만든다.
  void leaveAndReturn() {
    clock = clock.add(const Duration(seconds: 10));
    session.onLifecycle(AppLifecycleState.inactive);
    session.onLifecycle(AppLifecycleState.paused);
    clock = clock.add(const Duration(seconds: 30));
    session.onLifecycle(AppLifecycleState.resumed);
  }

  setUp(() {
    clock = DateTime(2026, 11, 2, 10);
    session = FocusSession(now: () => clock);
  });

  testWidgets('앱을 열면 시작 전 상태와 목표 칩, 빈 기록 안내가 보인다', (tester) async {
    await pumpPage(tester);

    expect(find.text('00:00:00'), findsOneWidget);
    expect(find.text('시작 전'), findsOneWidget);
    expect(find.text('아직 이탈 기록이 없습니다'), findsOneWidget);
    for (final label in ['20분', '25분', '40분', '60분', '직접 입력']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('휴식 시작'), findsNothing);
    expect(find.text('세션 요약 보기'), findsNothing);
  });

  testWidgets('시작 버튼을 누르면 집중 중이 되고 시작 버튼이 비활성화된다', (tester) async {
    await pumpPage(tester);

    expect(find.text('시작 전'), findsOneWidget);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();

    expect(find.text('집중 중'), findsOneWidget);
    final startButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '공부 시작'),
    );
    expect(startButton.onPressed, isNull);

    // 주기 갱신 타이머를 정리한다.
    await _endSession(tester);
    expect(find.text('종료됨'), findsOneWidget);
  });

  testWidgets('종료 버튼은 확인을 거치며 취소하면 계속 진행된다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();

    await tester.tap(find.widgetWithText(OutlinedButton, '종료'));
    await tester.pumpAndSettle();
    expect(find.text('세션을 종료할까요?'), findsOneWidget);

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(session.isRunning, isTrue);

    await _endSession(tester);
    expect(session.isRunning, isFalse);
  });

  testWidgets('복귀하면 사유 선택 시트가 뜨고 선택한 사유가 기록된다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();

    leaveAndReturn();
    await tester.pumpAndSettle();

    expect(find.text('방금 이탈은 어떤 이유였나요?'), findsOneWidget);
    await tester.tap(find.text('숏폼·SNS'));
    await tester.pumpAndSettle();

    expect(session.logs.single.reason, DistractionReason.shortForm);
    expect(session.confirmedCount, 1);

    await _endSession(tester);
  });

  testWidgets('기록을 눌러 사유를 바꿀 수 있다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    leaveAndReturn();
    await tester.pumpAndSettle();
    await tester.tap(find.text('숏폼·SNS'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    expect(find.text('이탈 사유 변경'), findsOneWidget);
    await tester.tap(find.text('공부 관련 앱 사용'));
    await tester.pumpAndSettle();

    expect(session.logs.single.reason, DistractionReason.studyApp);
    expect(session.confirmedCount, 0);
    expect(session.excludedCount, 1);

    await _endSession(tester);
  });

  testWidgets('기록 삭제는 확인 후에만 반영된다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    leaveAndReturn();
    await tester.pumpAndSettle();
    await tester.tap(find.text('숏폼·SNS'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(session.logs, hasLength(1));

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('삭제'));
    await tester.pumpAndSettle();
    expect(session.logs, isEmpty);

    await _endSession(tester);
  });

  testWidgets('종료하면 세션 요약이 뜨고 다시 볼 수 있다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    leaveAndReturn();
    await tester.pumpAndSettle();
    await tester.tap(find.text('숏폼·SNS'));
    await tester.pumpAndSettle();

    await _endSession(tester);

    expect(find.text('세션 요약'), findsOneWidget);
    expect(find.text('평균 30초 만에 돌아왔어요'), findsOneWidget);
    expect(find.text('숏폼·SNS · 1회 (100%)'), findsOneWidget);

    await _closeSummary(tester);
    expect(find.text('세션 요약'), findsNothing);

    await tester.tap(find.text('세션 요약 보기'));
    await tester.pumpAndSettle();
    expect(find.text('세션 요약'), findsOneWidget);
  });

  testWidgets('작은 폰 화면에서도 목표를 고른 채 레이아웃이 넘치지 않는다', (tester) async {
    await pumpPage(tester);
    tester.view.physicalSize = const Size(360, 640);

    await tester.tap(find.text('25분'));
    await tester.tap(find.text('공부 시작'));
    await tester.pump();

    expect(tester.takeException(), isNull);
    await _endSession(tester);
  });

  testWidgets('종료 요약에 이유에 맞는 처방 카드가 나온다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    leaveAndReturn();
    await tester.pumpAndSettle();
    await tester.tap(find.text('숏폼·SNS'));
    await tester.pumpAndSettle();

    await _endSession(tester);

    expect(find.text('다음엔 이렇게 해 볼까요?'), findsOneWidget);
    expect(find.textContaining('손이 닿지 않는 곳'), findsOneWidget);
    expect(find.text('이번 세션 기록만 본 참고용 제안이에요.'), findsOneWidget);
  });

  testWidgets('이탈이 없으면 끝까지 집중했다고 알려 준다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();

    await _endSession(tester);

    expect(find.text('끝까지 집중했어요'), findsOneWidget);
  });

  testWidgets('목표 칩을 고르면 진행 링이 생기고 다시 누르면 사라진다', (tester) async {
    await pumpPage(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.tap(find.text('25분'));
    await tester.pump();
    expect(session.goal, const Duration(minutes: 25));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(find.text('25분'));
    await tester.pump();
    expect(session.goal, isNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('직접 입력으로 목표를 정하고 잘못된 값은 거절한다', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('직접 입력'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField, '0');
    await tester.tap(find.text('확인'));
    await tester.pump();
    expect(find.text('1~600분 사이로 입력해 주세요'), findsOneWidget);
    expect(session.goal, isNull);

    await tester.enterText(_dialogField, '30');
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(session.goal, const Duration(minutes: 30));
    expect(find.text('30분'), findsOneWidget);
  });

  testWidgets('진행 중에는 목표를 바꿀 수 없다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();

    await tester.tap(find.text('25분'));
    await tester.pump();
    expect(session.goal, isNull);

    await _endSession(tester);
  });

  testWidgets('목표 시간을 채우면 한 번 알려 주고 세션은 계속된다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('20분'));
    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    expect(find.text('집중 중 · 목표 20분의 0%'), findsOneWidget);

    clock = clock.add(const Duration(minutes: 20));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('목표 시간을 채웠어요. 더 이어가도 좋아요.'), findsOneWidget);
    expect(find.text('목표 달성 · 계속 집중 중'), findsOneWidget);
    expect(session.isRunning, isTrue);

    await _endSession(tester);
    expect(find.text('20분 달성'), findsOneWidget);
  });

  testWidgets('휴식 버튼은 진행 중에만 보이고 휴식 중에는 타이머가 멈춘다', (tester) async {
    await pumpPage(tester);
    expect(find.text('휴식 시작'), findsNothing);

    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    clock = clock.add(const Duration(minutes: 5));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('00:05:00'), findsOneWidget);

    await tester.tap(find.text('휴식 시작'));
    await tester.pump();
    clock = clock.add(const Duration(minutes: 3));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('00:05:00'), findsOneWidget);
    expect(find.text('휴식 중 · 3분 0초'), findsOneWidget);

    await tester.tap(find.text('휴식 끝'));
    await tester.pump();
    clock = clock.add(const Duration(minutes: 1));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('00:06:00'), findsOneWidget);
    expect(find.text('집중 중'), findsOneWidget);

    await _endSession(tester);
    expect(find.text('휴식'), findsOneWidget);
    expect(find.text('3분 0초'), findsOneWidget);
  });

  testWidgets('휴식 중에 앱을 떠났다 돌아와도 사유를 묻지 않는다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    await tester.tap(find.text('휴식 시작'));
    await tester.pump();

    leaveAndReturn();
    await tester.pumpAndSettle();

    expect(find.text('방금 이탈은 어떤 이유였나요?'), findsNothing);
    expect(session.logs, isEmpty);

    await _endSession(tester);
  });

  testWidgets('이탈이 있으면 요약에 복귀 후 집중 구간이 나온다', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    leaveAndReturn();
    await tester.pumpAndSettle();
    await tester.tap(find.text('숏폼·SNS'));
    await tester.pumpAndSettle();
    clock = clock.add(const Duration(minutes: 7));

    await _endSession(tester);

    expect(find.text('복귀 후 평균 집중 구간'), findsOneWidget);
    expect(find.text('마지막 복귀 후 집중'), findsOneWidget);
    final lastRow = find
        .ancestor(of: find.text('마지막 복귀 후 집중'), matching: find.byType(Row))
        .first;
    expect(
      find.descendant(of: lastRow, matching: find.text('7분 0초')),
      findsOneWidget,
    );
  });
}
