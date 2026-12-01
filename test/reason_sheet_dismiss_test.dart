import 'dart:convert';

import 'package:f_gmt_main/data/study_store.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/ui/focus_timer_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sheetTitle = '방금 이탈은 어떤 이유였나요?';

/// 숫자 칸(확정 이탈·제외·미확정) 가운데 [label] 칸 안에서 [value] 글자를 찾는다.
Finder _inStat(String label, String value) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.text(value),
);

/// PRD 완료 기준 C4(AC 2)를 확인한다.
///
/// 첫 테스트는 폰에서 손으로 확인한 방법(이유 시트 바깥을 눌러 닫기)을 그대로 옮겨
/// 화면을 본다. 둘째 테스트는 공부를 끝낸 뒤 저장한 데이터를 다시 읽는다. 저장소는
/// 테스트용 메모리 대체품이라 폰에서 앱을 실제로 껐다 켜는 것은 아니다.
/// 순서는 둘 다 준비(Arrange), 실행(Act), 검증(Assert)이다.
void main() {
  testWidgets('이유 시트 바깥을 눌러 닫으면 "미선택"으로 남고 미확정으로 센다 (C4)', (tester) async {
    // 준비(Arrange): 시작 상태를 만든다.
    var clock = DateTime(2026, 11, 30, 10);
    final session = FocusSession(now: () => clock);
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: FocusTimerPage(session: session)),
    );
    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    // 10초 뒤 앱을 나갔다가 30초 뒤에 돌아온다.
    clock = clock.add(const Duration(seconds: 10));
    session.onLifecycle(AppLifecycleState.inactive);
    session.onLifecycle(AppLifecycleState.paused);
    clock = clock.add(const Duration(seconds: 30));
    session.onLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    // 시작 상태 확인: 이유 시트가 떠 있고, 누를 자리는 시트 바깥이다.
    const outside = Offset(20, 20);
    expect(find.text(_sheetTitle), findsOneWidget);
    expect(tester.getRect(find.byType(BottomSheet)).contains(outside), isFalse);

    // 실행(Act): 이유를 고르지 않고 시트 바깥을 누른다.
    await tester.tapAt(outside);
    await tester.pumpAndSettle();

    // 검증(Assert): PRD의 기대와 비교한다.
    // 1) 시트가 닫히고 다시 묻지 않는다.
    expect(find.text(_sheetTitle), findsNothing);
    expect(session.awaitingReason, isNull);
    // 2) 30초 이탈 한 건이 지워지지 않고 "미선택"으로 남는다.
    expect(session.logs, hasLength(1));
    expect(session.logs.single.duration, const Duration(seconds: 30));
    expect(session.logs.single.reason, DistractionReason.unselected);
    expect(find.text('미선택'), findsOneWidget);
    // 3) 미확정으로 따로 세고, 확정 이탈과 제외에는 넣지 않는다.
    expect(_inStat('미확정', '1회'), findsOneWidget);
    expect(_inStat('확정 이탈', '0회'), findsOneWidget);
    expect(_inStat('제외', '0회'), findsOneWidget);

    // 정리: 화면을 치워 갱신 타이머를 끝낸다.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('닫아서 남은 "미선택"은 공부를 끝내 저장한 뒤 다시 읽어도 그대로다 (C4)', (tester) async {
    // 준비(Arrange): 저장소를 붙인 화면에서 30초 이탈 뒤 시트 바깥을 눌러 닫는다.
    SharedPreferences.setMockInitialValues({}); // 폰 저장소 대신 쓰는 메모리 대체품
    final prefs = await SharedPreferences.getInstance();
    final store = StudyStore(prefs);
    var clock = DateTime(2026, 11, 30, 10);
    final session = FocusSession(now: () => clock);
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: FocusTimerPage(session: session, store: store),
      ),
    );
    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    clock = clock.add(const Duration(seconds: 10));
    session.onLifecycle(AppLifecycleState.inactive);
    session.onLifecycle(AppLifecycleState.paused);
    clock = clock.add(const Duration(seconds: 30));
    session.onLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    // 시작 상태 확인: 시트는 닫혔고, 끝난 공부는 아직 저장되지 않았다.
    expect(find.text(_sheetTitle), findsNothing);
    expect(store.records, isEmpty);

    // 실행(Act): 공부를 종료하고 저장이 끝날 때까지 기다린다.
    await tester.tap(find.widgetWithText(OutlinedButton, '종료'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('종료')),
    );
    await tester.pumpAndSettle();
    await store.saved;

    // 검증(Assert): 저장한 데이터를 다시 읽어 PRD의 기대와 비교한다.
    await prefs.reload();
    // 1) 저장한 글자에 "미선택"의 코드가 적혀 있다. 읽을 때는 빈 값이나 모르는 코드도
    //    미선택이 되므로, 읽은 결과만 보면 이유가 빠진 채 저장돼도 알 수 없다.
    final saved =
        jsonDecode(prefs.getString('records_v1') ?? '[]') as List<dynamic>;
    expect(saved, hasLength(1));
    final savedRecord = saved.single as Map<String, dynamic>;
    final savedLogs = savedRecord['logs'] as List<dynamic>;
    expect(savedLogs, hasLength(1));
    final savedLog = savedLogs.single as Map<String, dynamic>;
    expect(savedLog['reason'], 'unselected');
    // 2) 앱을 켤 때처럼 저장소를 새로 만들어 읽어도 30초 이탈 한 건이 "미선택"이다.
    final reopened = StudyStore(prefs);
    expect(reopened.records, hasLength(1));
    final log = reopened.records.single.logs.single;
    expect(log.duration, const Duration(seconds: 30));
    expect(log.reason, DistractionReason.unselected);

    // 정리: 화면을 치워 남은 대화창과 타이머를 끝낸다.
    await tester.pumpWidget(const SizedBox());
  });
}
