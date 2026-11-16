// 웹(크롬)에서는 안 도는 안드로이드 전용 화면을 PC 에서 그린다: 복귀 미션 화면, 알림+미션 권한 안내.
// 앱 코드(MissionPage, SettingsPage)는 그대로 쓰고, 안드로이드 알림 통로만 가짜로 넣는다.
//
//   SCREENSHOT_DIR=<저장할 폴더> flutter test tool/screenshots_nudge_test.dart
//
// 실제 폰에서 찍은 화면이 아니라 PC 에서 그린 화면이다. 기본 저장 위치는 docs/pdf/v1.1/img.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:f_gmt_main/data/study_store.dart';
import 'package:f_gmt_main/nudge/nudge_platform.dart';
import 'package:f_gmt_main/nudge/nudge_scope.dart';
import 'package:f_gmt_main/ui/app_theme.dart';
import 'package:f_gmt_main/ui/mission_page.dart';
import 'package:f_gmt_main/ui/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _outDir = Platform.environment['SCREENSHOT_DIR'] ?? 'docs/pdf/v1.1/img';
const _family = 'Malgun';
const _goal = '이차함수 꼭짓점 문제 5개 풀기';

/// 권한이 없는 폰을 흉내 내는 가짜 안드로이드 통로.
class _FakePlatform implements NudgePlatform {
  @override
  Future<bool> hasOverlayPermission() async => false;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> startService({required String title, required String body}) async {}
  @override
  Future<void> stopService() async {}
  @override
  Future<void> show({required String title, required String body}) async {}
  @override
  Future<void> cancel() async {}
  @override
  Future<void> openOverlaySettings() async {}
  @override
  Future<void> bringToFront() async {}
}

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

  Future<void> open(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(360, 800),
    bool dark = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      NudgeScope(
        platform: _FakePlatform(),
        child: RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(fontFamily: _family),
            darkTheme: AppTheme.dark(fontFamily: _family),
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            home: home,
          ),
        ),
      ),
    );
    await tester.pump();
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

  testWidgets('복귀 미션: 시작 / 따라 쓰는 중 / 다 씀 / 10초 뒤 건너뛰기', (tester) async {
    await open(tester, const MissionPage(goalText: _goal));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600)); // 라벨 애니메이션과 버튼 색 전환이 끝난 뒤 찍는다
    await shot(tester, 'm1_mission_start');

    await tester.enterText(find.byType(TextField), '이차함수 꼭짓점 문제');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600)); // 버튼 색 전환이 끝나도록 한 번 더
    await shot(tester, 'm2_mission_typing');

    await tester.enterText(find.byType(TextField), _goal);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600)); // 버튼 색 전환이 끝나도록 한 번 더
    await shot(tester, 'm3_mission_done');

    // 10초가 지나 "지금은 건너뛸게요"가 나타난 모습. 글자를 먼저 쓰고 오래 기다리면 입력칸이 한쪽으로
    // 밀려 앞 글자가 잘려 찍히므로, 기다린 뒤에 글자를 쓴다.
    await tester.enterText(find.byType(TextField), '');
    await tester.pump(const Duration(seconds: 11));
    await tester.enterText(find.byType(TextField), '이차함수 꼭짓점 문제');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await shot(tester, 'm4_mission_skip');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('복귀 미션 다크', (tester) async {
    await open(tester, const MissionPage(goalText: _goal), dark: true);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600)); // 버튼 색 전환이 끝나도록 한 번 더
    await shot(tester, 'm5_mission_dark');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('설정: 알림+미션을 고르면 권한 안내', (tester) async {
    final store = StudyStore();
    await open(
      tester,
      SettingsPage(store: store),
      size: const Size(360, 1500),
    );
    await tester.tap(find.text('알림+미션'));
    await tester.pumpAndSettle();
    await shot(tester, 'm6_permission_dialog');

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    await shot(tester, 'm7_settings_mission_on');
    await tester.pumpWidget(const SizedBox());
  });
}
