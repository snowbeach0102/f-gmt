import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/ui/focus_timer_page.dart';

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

Future<void> _endSession(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(OutlinedButton, '종료'));
  await tester.pumpAndSettle();
  await tester.tap(_dialogButton('종료'));
  await tester.pumpAndSettle();
}

void main() {
  late DateTime clock;
  late FocusSession session;

  Future<void> pumpPage(WidgetTester tester) async {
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
}
