// 13주차 과제의 C4 사례(이유 시트를 고르지 않고 닫기)를 PC에서 그림으로 남긴다.
// 순서는 test/reason_sheet_dismiss_test.dart 와 같다. 앱 코드(FocusTimerPage)는 그대로 쓴다.
//
//   flutter test tool/screenshots_c4_test.dart
//
// 실제 폰에서 찍은 화면이 아니라 PC 에서 그린 화면이다.
// 기본 저장 위치는 docs/13주차_과제/img (SCREENSHOT_DIR 로 바꿀 수 있다).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/ui/app_theme.dart';
import 'package:f_gmt_main/ui/focus_timer_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _outDir = Platform.environment['SCREENSHOT_DIR'] ?? 'docs/13주차_과제/img';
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

/// 이유 시트를 닫기 전과 닫은 후의 화면을 PNG 두 장으로 저장한다.
void main() {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? r'C:\flutter';

  setUpAll(() async {
    await _loadFont(_family, [
      r'C:\Windows\Fonts\malgun.ttf',
      r'C:\Windows\Fonts\malgunbd.ttf',
    ]);
    await _loadFont('MaterialIcons', [
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
  });

  testWidgets('C4: 시트를 닫기 전과 닫은 후', (tester) async {
    final key = GlobalKey();
    var clock = DateTime(2026, 11, 30, 10);
    final session = FocusSession(now: () => clock);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> shot(String name) async {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory(_outDir).createSync(recursive: true);
        File('$_outDir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(fontFamily: _family),
          home: FocusTimerPage(session: session),
        ),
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
    await shot('c4_1_before_sheet_open');

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await shot('c4_2_after_tap_outside');

    await tester.pumpWidget(const SizedBox());
  });
}
