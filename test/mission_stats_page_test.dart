// 통계 탭의 "복귀 미션" 카드: 미션이 뜬 이탈이 있을 때만 보이고, 숫자와 관찰 문장이 맞게 나온다.
import 'package:f_gmt_main/data/study_store.dart';
import 'package:f_gmt_main/models/distraction_log.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/models/study_record.dart';
import 'package:f_gmt_main/ui/app_theme.dart';
import 'package:f_gmt_main/ui/stats_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _statsNow = DateTime(2026, 11, 9, 22);

DistractionLog _log(
  DateTime base,
  int startMinute,
  int awayMinutes,
  MissionOutcome outcome,
) {
  final leftAt = base.add(Duration(minutes: startMinute));
  return DistractionLog(
      leftAt: leftAt,
      returnedAt: leftAt.add(Duration(minutes: awayMinutes)),
    )
    ..reason = DistractionReason.shortForm
    ..missionShown = outcome != MissionOutcome.none
    ..missionDone = outcome == MissionOutcome.done;
}

/// 하루 한 세션(20:00~21:30). 이탈 셋: 20:10 4분(미션 [first]) / 20:40 5분 / 21:10 4분(마지막).
StudyRecord _record(
  String id,
  DateTime day, {
  MissionOutcome first = MissionOutcome.done,
}) {
  final start = DateTime(day.year, day.month, day.day, 20);
  return StudyRecord(
    id: id,
    startedAt: start,
    endedAt: start.add(const Duration(minutes: 90)),
    logs: [
      _log(start, 10, 4, first),
      _log(start, 40, 5, MissionOutcome.none),
      _log(start, 70, 4, MissionOutcome.none),
    ],
  );
}

void main() {
  late StudyStore store;

  setUp(() => store = StudyStore());

  Future<void> pumpStats(
    WidgetTester tester, {
    Size size = const Size(800, 2600),
    ThemeMode mode = ThemeMode.light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: mode,
        home: StatsPage(store: store, now: () => _statsNow),
      ),
    );
    await tester.pumpAndSettle();
  }

  void seedMissionDays() {
    store.upsertRecord(_record('a', DateTime(2026, 11, 7)));
    store.upsertRecord(_record('b', DateTime(2026, 11, 8)));
    store.upsertRecord(_record('c', DateTime(2026, 11, 9)));
  }

  testWidgets('미션이 뜬 이탈이 있으면 세 묶음을 나란히 보여 준다', (tester) async {
    seedMissionDays();
    await pumpStats(tester);

    expect(find.text('복귀 미션'), findsOneWidget);
    expect(find.textContaining('3분 이상 확정 이탈 9회 기준이에요'), findsOneWidget);
    expect(find.textContaining('미션이 뜬 3회 중 0회는 건너뛰었어요'), findsOneWidget);
    for (final header in ['마침', '건너뜀', '미션 없음']) {
      expect(find.text(header), findsOneWidget);
    }
    // 마침: 3회, 평균 이탈 4분 0초, 복귀 후 집중 26분 0초(20:14~20:40)
    expect(find.text('3회'), findsWidgets);
    expect(find.text('4분 0초'), findsOneWidget);
    // 미션 없음: 5분과 4분의 평균 이탈, 복귀 후 집중 25분 0초(20:45~21:10)
    expect(find.text('4분 30초'), findsOneWidget);
    expect(find.text('26분 0초'), findsOneWidget);
    // 건너뜀은 비어 있어서 평균이 없다.
    expect(find.text('0회'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('두 묶음 모두 3건 이상이면 관찰 문장이 붙고 원인은 단정하지 않는다', (tester) async {
    seedMissionDays();
    await pumpStats(tester);

    // 마침 복귀 후 26분 vs 미션 없음 25분(20:45~21:10)
    expect(find.text('복귀 후 집중 구간:\n미션을 마친 쪽이 1분 0초 더 길었어요'), findsOneWidget);
    expect(find.textContaining('기록만 본 참고용이에요'), findsWidgets);
    expect(find.textContaining('미션 쪽이 짧게 나오는 건 자연스러워요'), findsOneWidget);
  });

  testWidgets('건너뛴 이탈은 건너뜀 묶음에 세고 건너뛴 횟수를 적는다', (tester) async {
    store.upsertRecord(
      _record('a', DateTime(2026, 11, 8), first: MissionOutcome.skipped),
    );
    store.upsertRecord(_record('b', DateTime(2026, 11, 9)));
    await pumpStats(tester);

    expect(find.textContaining('미션이 뜬 2회 중 1회는 건너뛰었어요'), findsOneWidget);
  });

  testWidgets('묶음의 이탈이 3건 미만이면 관찰 문장은 만들지 않는다', (tester) async {
    store.upsertRecord(_record('a', DateTime(2026, 11, 8)));
    store.upsertRecord(_record('b', DateTime(2026, 11, 9)));
    await pumpStats(tester);

    expect(find.text('복귀 미션'), findsOneWidget);
    expect(find.textContaining('복귀 후 집중 구간:'), findsNothing);
  });

  testWidgets('미션이 한 번도 안 떴으면 카드를 보이지 않는다', (tester) async {
    store.upsertRecord(
      _record('a', DateTime(2026, 11, 8), first: MissionOutcome.none),
    );
    store.upsertRecord(
      _record('b', DateTime(2026, 11, 9), first: MissionOutcome.none),
    );
    await pumpStats(tester);

    expect(find.text('이탈 이유'), findsOneWidget);
    expect(find.text('복귀 미션'), findsNothing);
  });

  testWidgets('기록이 없으면 빈 화면이고 카드도 없다', (tester) async {
    await pumpStats(tester);

    expect(find.text('복귀 미션'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('360 폭 폰 화면에서 넘치지 않는다 ($mode)', (tester) async {
      seedMissionDays();
      await pumpStats(tester, size: const Size(360, 2600), mode: mode);

      expect(find.text('복귀 미션'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
