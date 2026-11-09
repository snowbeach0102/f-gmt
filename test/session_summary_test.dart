import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/session/focus_session.dart';

void main() {
  late DateTime clock;
  late FocusSession session;

  void advance(Duration duration) => clock = clock.add(duration);

  /// [minutesIn] 분 시점에 [away] 동안 나갔다 돌아와 사유를 고른다.
  void leave(
    int minutesIn,
    Duration away,
    DistractionReason? reason,
  ) {
    clock = DateTime(2026, 11, 9, 20).add(Duration(minutes: minutesIn));
    session.onLifecycle(AppLifecycleState.inactive);
    session.onLifecycle(AppLifecycleState.paused);
    advance(away);
    session.onLifecycle(AppLifecycleState.resumed);
    if (reason != null) {
      session.setReason(reason);
    } else {
      session.skipReason();
    }
  }

  void finishAt(int minutesIn) {
    clock = DateTime(2026, 11, 9, 20).add(Duration(minutes: minutesIn));
    session.end();
  }

  setUp(() {
    clock = DateTime(2026, 11, 9, 20);
    session = FocusSession(now: () => clock)..start();
  });

  group('세션 요약', () {
    test('종료 전에는 요약이 없다', () {
      expect(session.summary, isNull);
    });

    test('확정 이탈로만 집중 구간을 끊고 제외 시간은 뺀다', () {
      leave(25, const Duration(minutes: 4), DistractionReason.shortForm);
      leave(48, const Duration(minutes: 6), DistractionReason.shortForm);
      leave(65, const Duration(minutes: 1), DistractionReason.studyApp);
      leave(80, const Duration(minutes: 3), DistractionReason.stuck);
      finishAt(90);

      final summary = session.summary!;
      expect(summary.confirmedCount, 3);
      expect(summary.averageAway, const Duration(minutes: 4, seconds: 20));
      // 25분, 19분, 26분-1분=25분, 마지막 7분
      expect(summary.longestStretch, const Duration(minutes: 25));
    });

    test('이유는 많은 순서로 비중과 함께 나온다', () {
      leave(10, const Duration(minutes: 1), DistractionReason.stuck);
      leave(20, const Duration(minutes: 1), DistractionReason.shortForm);
      leave(30, const Duration(minutes: 1), DistractionReason.shortForm);
      leave(40, const Duration(minutes: 1), DistractionReason.studyApp);
      finishAt(60);

      final shares = session.summary!.reasonShares;
      expect(shares.map((s) => s.reason), [
        DistractionReason.shortForm,
        DistractionReason.stuck,
      ]);
      expect(shares.first.count, 2);
      expect(shares.first.share, closeTo(2 / 3, 1e-9));
    });

    test('확정 이탈이 없으면 평균이 없고 세션 전체가 한 구간이다', () {
      leave(10, const Duration(minutes: 2), DistractionReason.screenOffOrCall);
      finishAt(30);

      final summary = session.summary!;
      expect(summary.confirmedCount, 0);
      expect(summary.averageAway, isNull);
      expect(summary.reasonShares, isEmpty);
      expect(summary.longestStretch, const Duration(minutes: 28));
    });

    test('사유를 고르지 않은 이탈은 구간을 끊지 않고 시간만 뺀다', () {
      leave(10, const Duration(minutes: 2), null);
      finishAt(30);

      final summary = session.summary!;
      expect(session.undecidedCount, 1);
      expect(summary.confirmedCount, 0);
      expect(summary.longestStretch, const Duration(minutes: 28));
    });

    test('이탈이 하나도 없으면 전체 시간이 가장 긴 구간이다', () {
      finishAt(45);
      expect(session.summary!.longestStretch, const Duration(minutes: 45));
    });
  });

  group('목표 시간', () {
    test('목표를 정하면 진행률과 달성 여부를 알 수 있다', () {
      session.end();
      session.setGoal(const Duration(minutes: 20));
      session.start();

      advance(const Duration(minutes: 5));
      expect(session.progress, closeTo(0.25, 1e-9));
      expect(session.goalReached, isFalse);

      advance(const Duration(minutes: 15));
      expect(session.goalReached, isTrue);

      advance(const Duration(minutes: 10));
      expect(session.progress, 1.0);
    });

    test('진행 중에는 목표를 바꿀 수 없다', () {
      session.setGoal(const Duration(minutes: 20));
      expect(session.goal, isNull);
    });

    test('0 이하의 목표는 목표 없음이다', () {
      session.end();
      session.setGoal(const Duration(minutes: 20));
      session.setGoal(Duration.zero);
      expect(session.goal, isNull);
      expect(session.progress, isNull);
      expect(session.goalReached, isFalse);
    });

    test('목표는 다음 세션에도 유지된다', () {
      session.end();
      session.setGoal(const Duration(minutes: 25));
      session.start();
      session.end();
      session.start();
      expect(session.goal, const Duration(minutes: 25));
    });
  });
}
