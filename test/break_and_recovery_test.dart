import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/session/focus_session.dart';

void main() {
  late DateTime clock;
  late FocusSession session;

  DateTime at(int minutes) =>
      DateTime(2026, 11, 9, 20).add(Duration(minutes: minutes));

  void goTo(int minutes) => clock = at(minutes);

  void leave(int minutesIn, Duration away, DistractionReason? reason) {
    goTo(minutesIn);
    session.onLifecycle(AppLifecycleState.inactive);
    session.onLifecycle(AppLifecycleState.paused);
    clock = clock.add(away);
    session.onLifecycle(AppLifecycleState.resumed);
    if (reason != null) {
      session.setReason(reason);
    } else {
      session.skipReason();
    }
  }

  setUp(() {
    clock = at(0);
    session = FocusSession(now: () => clock)..start();
  });

  group('휴식 모드', () {
    test('휴식은 진행 중에만 시작할 수 있고 두 번 시작되지 않는다', () {
      session.end();
      expect(session.startBreak(), isFalse);

      session.start();
      expect(session.startBreak(), isTrue);
      expect(session.startBreak(), isFalse);
      expect(session.isOnBreak, isTrue);
    });

    test('휴식 시간은 집중 시간에서 빠지고 경과 시간은 그대로다', () {
      goTo(10);
      session.startBreak();
      goTo(15);
      expect(session.currentBreak, const Duration(minutes: 5));
      expect(session.focusTime, const Duration(minutes: 10));
      session.endBreak();

      goTo(20);
      expect(session.elapsed, const Duration(minutes: 20));
      expect(session.breakTotal, const Duration(minutes: 5));
      expect(session.focusTime, const Duration(minutes: 15));
      expect(session.isOnBreak, isFalse);
    });

    test('휴식 중에는 앱을 떠나도 이탈로 기록하지 않는다', () {
      goTo(5);
      session.startBreak();
      leave(6, const Duration(minutes: 3), DistractionReason.shortForm);

      expect(session.logs, isEmpty);
      expect(session.awaitingReason, isNull);
    });

    test('휴식이 끝나면 다시 이탈을 기록한다', () {
      goTo(5);
      session.startBreak();
      goTo(8);
      session.endBreak();
      leave(10, const Duration(minutes: 1), DistractionReason.shortForm);

      expect(session.logs, hasLength(1));
    });

    test('휴식 중에 세션을 끝내면 그 휴식도 닫힌다', () {
      goTo(10);
      session.startBreak();
      goTo(14);
      session.end();

      expect(session.isOnBreak, isFalse);
      expect(session.breaks.single.duration, const Duration(minutes: 4));
      expect(session.focusTime, const Duration(minutes: 10));
    });

    test('새 세션을 시작하면 지난 휴식이 지워진다', () {
      goTo(10);
      session.startBreak();
      session.end();
      session.start();

      expect(session.breaks, isEmpty);
      expect(session.isOnBreak, isFalse);
    });

    test('목표 진행률은 휴식을 뺀 집중 시간으로 계산한다', () {
      session.end();
      session.setGoal(const Duration(minutes: 20));
      session.start();
      goTo(5);
      session.startBreak();
      goTo(10);
      session.endBreak();
      goTo(15);

      // 경과 15분 중 휴식 5분 → 집중 10분
      expect(session.progress, closeTo(0.5, 1e-9));
      expect(session.goalReached, isFalse);
    });
  });

  group('휴식이 들어간 요약', () {
    test('집중 구간에서 휴식 시간을 뺀다', () {
      goTo(10);
      session.startBreak();
      goTo(15);
      session.endBreak();
      leave(20, const Duration(minutes: 2), DistractionReason.stuck);
      goTo(30);
      session.end();

      final summary = session.summary!;
      // 첫 구간 20분 - 휴식 5분 = 15분, 마지막 구간 8분
      expect(summary.longestStretch, const Duration(minutes: 15));
    });

    test('휴식만 있으면 이탈은 0회이고 휴식을 뺀 시간이 구간이다', () {
      goTo(10);
      session.startBreak();
      goTo(20);
      session.endBreak();
      goTo(30);
      session.end();

      final summary = session.summary!;
      expect(summary.confirmedCount, 0);
      expect(summary.longestStretch, const Duration(minutes: 20));
    });
  });

  group('복귀 후 집중 구간', () {
    test('복귀 후 평균은 마지막 구간을 빼고, 마지막 구간은 따로 나온다', () {
      leave(25, const Duration(minutes: 4), DistractionReason.shortForm);
      leave(48, const Duration(minutes: 6), DistractionReason.shortForm);
      leave(65, const Duration(minutes: 1), DistractionReason.studyApp);
      leave(80, const Duration(minutes: 3), DistractionReason.stuck);
      goTo(90);
      session.end();

      final summary = session.summary!;
      // 복귀 후 구간: 19분(20:29~20:48), 25분(20:54~21:20 중 1분 제외)
      expect(summary.afterReturnAverage, const Duration(minutes: 22));
      expect(summary.lastStretch, const Duration(minutes: 7));
    });

    test('이탈이 한 번이면 복귀 후 평균은 없고 마지막 구간만 있다', () {
      leave(10, const Duration(minutes: 2), DistractionReason.stuck);
      goTo(40);
      session.end();

      final summary = session.summary!;
      expect(summary.afterReturnAverage, isNull);
      expect(summary.lastStretch, const Duration(minutes: 28));
    });

    test('확정 이탈이 없으면 둘 다 없다', () {
      leave(10, const Duration(minutes: 2), DistractionReason.studyApp);
      goTo(30);
      session.end();

      final summary = session.summary!;
      expect(summary.afterReturnAverage, isNull);
      expect(summary.lastStretch, isNull);
    });
  });
}
