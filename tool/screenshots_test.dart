// 문서(PDF)에 넣을 앱 화면 그림을 만든다. 앱 코드는 그대로 쓰고, 가짜 시계로 상태만 만든다.
//
//   flutter test tool/screenshots_test.dart
//
// 결과는 docs/pdf/img/ 에 저장된다. 실제 폰에서 찍은 화면이 아니라 PC에서 그린 화면이다.
// 글꼴은 Windows 의 맑은 고딕과 Flutter SDK 의 아이콘 글꼴을 불러와 쓴다.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/ui/app_theme.dart';
import 'package:f_gmt_main/ui/focus_timer_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// 기본은 문서용 폴더. SCREENSHOT_DIR 로 다른 곳에 저장할 수 있다.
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

void main() {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? r'C:\flutter';
  final key = GlobalKey();
  late DateTime clock;

  DateTime at(int minutes, [int seconds = 0]) => DateTime(
    2026,
    11,
    9,
    20,
  ).add(Duration(minutes: minutes, seconds: seconds));

  FocusSession newSession() => FocusSession(now: () => clock);

  void leave(
    FocusSession s,
    DateTime when,
    Duration away,
    DistractionReason? reason,
  ) {
    clock = when;
    s.onLifecycle(AppLifecycleState.inactive);
    s.onLifecycle(AppLifecycleState.paused);
    clock = when.add(away);
    s.onLifecycle(AppLifecycleState.resumed);
    if (reason != null) {
      s.setReason(reason);
    } else {
      s.skipReason();
    }
  }

  Future<void> open(
    WidgetTester tester,
    FocusSession session, {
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
          home: FocusTimerPage(session: session),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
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

  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
        .resetPhysicalSize();
  });

  testWidgets('1. 시작 전', (tester) async {
    clock = at(0);
    await open(tester, newSession());
    await shot(tester, 's1_idle');
    await close(tester);
  });

  testWidgets('2. 집중 중 (목표 25분, 이탈 2번)', (tester) async {
    clock = at(0);
    final s = newSession()..setGoal(const Duration(minutes: 25));
    s.start();
    leave(
      s,
      at(4, 20),
      const Duration(minutes: 2, seconds: 10),
      DistractionReason.shortForm,
    );
    leave(
      s,
      at(9, 30),
      const Duration(minutes: 1, seconds: 5),
      DistractionReason.stuck,
    );
    clock = at(17, 10);
    await open(tester, s);
    await shot(tester, 's2_running');
    await close(tester);
  });

  testWidgets('3. 복귀 직후 이유 선택', (tester) async {
    clock = at(0);
    final s = newSession()..setGoal(const Duration(minutes: 25));
    s.start();
    clock = at(8);
    await open(tester, s);
    s.onLifecycle(AppLifecycleState.inactive);
    s.onLifecycle(AppLifecycleState.paused);
    clock = at(10, 5);
    s.onLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await shot(tester, 's3_reason_sheet');
    await tester.tapAt(const Offset(180, 60));
    await tester.pumpAndSettle();
    await close(tester);
  });

  testWidgets('4. 휴식 중', (tester) async {
    clock = at(0);
    final s = newSession()..setGoal(const Duration(minutes: 25));
    s.start();
    clock = at(12);
    s.startBreak();
    clock = at(14, 5);
    await open(tester, s);
    await shot(tester, 's4_break');
    await close(tester);
  });

  testWidgets('5. 목표 달성', (tester) async {
    clock = at(0);
    final s = newSession()..setGoal(const Duration(minutes: 25));
    await open(tester, s);
    await tester.tap(find.text('공부 시작'));
    await tester.pump();
    clock = at(25, 30);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 500));
    await shot(tester, 's5_goal');
    await tester.tap(find.widgetWithText(OutlinedButton, '종료'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('종료')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    await close(tester);
  });

  testWidgets('6. 종료 요약 (90분 예시)', (tester) async {
    clock = at(0);
    final s = newSession()..setGoal(const Duration(minutes: 60));
    s.start();
    leave(s, at(25), const Duration(minutes: 4), DistractionReason.shortForm);
    leave(s, at(48), const Duration(minutes: 6), DistractionReason.shortForm);
    leave(s, at(65), const Duration(minutes: 1), DistractionReason.studyApp);
    leave(s, at(80), const Duration(minutes: 3), DistractionReason.stuck);
    clock = at(90);
    await open(tester, s, size: const Size(360, 900));
    await tester.tap(find.widgetWithText(OutlinedButton, '종료'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('종료')),
    );
    await tester.pumpAndSettle();
    await shot(tester, 's6_summary');
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    await shot(tester, 's7_ended');
    await close(tester);
  });

  // 다크 모드. 같은 상태를 어두운 테마로 그린다.
  testWidgets('8. 다크: 집중 중', (tester) async {
    clock = at(0);
    final s = newSession()..setGoal(const Duration(minutes: 25));
    s.start();
    leave(
      s,
      at(4, 20),
      const Duration(minutes: 2, seconds: 10),
      DistractionReason.shortForm,
    );
    leave(
      s,
      at(9, 30),
      const Duration(minutes: 1, seconds: 5),
      DistractionReason.stuck,
    );
    clock = at(17, 10);
    await open(tester, s, dark: true);
    await shot(tester, 's2_running_dark');
    await close(tester);
  });

  testWidgets('9. 다크: 이유 선택', (tester) async {
    clock = at(0);
    final s = newSession()..setGoal(const Duration(minutes: 25));
    s.start();
    clock = at(8);
    await open(tester, s, dark: true);
    s.onLifecycle(AppLifecycleState.inactive);
    s.onLifecycle(AppLifecycleState.paused);
    clock = at(10, 5);
    s.onLifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await shot(tester, 's3_reason_sheet_dark');
    await tester.tapAt(const Offset(180, 60));
    await tester.pumpAndSettle();
    await close(tester);
  });

  testWidgets('10. 다크: 종료 요약', (tester) async {
    clock = at(0);
    final s = newSession()..setGoal(const Duration(minutes: 60));
    s.start();
    leave(s, at(25), const Duration(minutes: 4), DistractionReason.shortForm);
    leave(s, at(48), const Duration(minutes: 6), DistractionReason.shortForm);
    leave(s, at(65), const Duration(minutes: 1), DistractionReason.studyApp);
    leave(s, at(80), const Duration(minutes: 3), DistractionReason.stuck);
    clock = at(90);
    await open(tester, s, size: const Size(360, 900), dark: true);
    await tester.tap(find.widgetWithText(OutlinedButton, '종료'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('종료')),
    );
    await tester.pumpAndSettle();
    await shot(tester, 's6_summary_dark');
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    await close(tester);
  });
}
