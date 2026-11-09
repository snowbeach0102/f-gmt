import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/ui/app_theme.dart';
import 'package:f_gmt_main/ui/focus_timer_page.dart';
import 'package:f_gmt_main/ui/reason_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime clock;
  late FocusSession session;

  setUp(() {
    clock = DateTime(2026, 11, 9, 20);
    session = FocusSession(now: () => clock);
  });

  Future<void> pumpApp(WidgetTester tester, ThemeMode mode, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: mode,
        home: FocusTimerPage(session: session),
      ),
    );
  }

  testWidgets('라이트 테마는 노트 같은 밝은 바탕과 청록 포인트를 쓴다', (tester) async {
    await pumpApp(tester, ThemeMode.light, const Size(360, 780));

    final context = tester.element(find.byType(FocusTimerPage));
    final theme = Theme.of(context);
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF6F5F1));
    expect(AppColors.of(context).focus, const Color(0xFF0F766E));
    expect(tester.takeException(), isNull);
  });

  testWidgets('다크 테마는 어두운 바탕으로 바뀌고 색도 함께 바뀐다', (tester) async {
    await pumpApp(tester, ThemeMode.dark, const Size(360, 780));

    final context = tester.element(find.byType(FocusTimerPage));
    final theme = Theme.of(context);
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF111618));
    expect(AppColors.of(context).focus, AppColors.dark.focus);
    expect(AppColors.of(context).focus, isNot(AppColors.light.focus));
    expect(tester.takeException(), isNull);
  });

  testWidgets('다크 테마에서도 이유 시트와 요약 창이 오류 없이 뜬다', (tester) async {
    await pumpApp(tester, ThemeMode.dark, const Size(360, 780));
    session.start();
    clock = clock.add(const Duration(minutes: 5));
    session.onLifecycle(AppLifecycleState.inactive);
    session.onLifecycle(AppLifecycleState.paused);
    clock = clock.add(const Duration(minutes: 1));
    session.onLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('방금 이탈은 어떤 이유였나요?'), findsOneWidget);
    expect(find.text("고르지 않고 닫으면 '미선택'으로 남아요."), findsOneWidget);
    await tester.tap(find.text('숏폼·SNS'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, '종료'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('종료')),
    );
    await tester.pumpAndSettle();

    expect(find.text('세션 요약'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('제외되는 이유에만 횟수에서 빠진다는 안내가 붙는다', (tester) async {
    await pumpApp(tester, ThemeMode.light, const Size(360, 780));
    session.start();
    session.onLifecycle(AppLifecycleState.inactive);
    session.onLifecycle(AppLifecycleState.paused);
    clock = clock.add(const Duration(seconds: 30));
    session.onLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    // 제외 이유는 공부 관련 앱, 화면 꺼짐·전화 두 가지다.
    expect(find.text('이탈 횟수에서는 빼요'), findsNWidgets(2));
  });

  testWidgets('넓은 화면(웹)에서도 본문이 폰 너비 정도로 모이고 오류가 없다', (tester) async {
    await pumpApp(tester, ThemeMode.light, const Size(1800, 900));
    session.start();
    clock = clock.add(const Duration(minutes: 3));
    await tester.pump();

    expect(
      tester.getSize(find.byType(Card).first).width,
      lessThanOrEqualTo(560),
    );
    expect(tester.takeException(), isNull);
  });

  test('모든 이유에 아이콘이 있고 분류마다 다른 색을 쓴다', () {
    for (final reason in DistractionReason.values) {
      expect(reasonIcon(reason), isA<IconData>());
    }
    final confirmed = reasonTone(AppColors.light, ReasonCategory.confirmed);
    final excluded = reasonTone(AppColors.light, ReasonCategory.excluded);
    final undecided = reasonTone(AppColors.light, ReasonCategory.undecided);
    expect({confirmed.fg, excluded.fg, undecided.fg}, hasLength(3));
  });
}
