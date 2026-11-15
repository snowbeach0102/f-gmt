import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:f_gmt_main/core/logical_day.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/session/focus_session.dart';

void main() {
  late DateTime clock;
  late FocusSession session;

  void advance(Duration duration) => clock = clock.add(duration);

  setUp(() {
    clock = DateTime(2026, 11, 2, 10);
    session = FocusSession(now: () => clock);
  });

  group('절대 시각 타이머', () {
    test('틱 없이 시계만 흘러도 경과 시간이 정확하다', () {
      session.start();
      advance(const Duration(minutes: 30, seconds: 7));
      expect(session.elapsed, const Duration(minutes: 30, seconds: 7));
    });

    test('종료하면 경과 시간이 멈춘다', () {
      session.start();
      advance(const Duration(minutes: 5));
      session.end();
      advance(const Duration(minutes: 5));
      expect(session.elapsed, const Duration(minutes: 5));
    });

    test('진행 중에 시작을 다시 눌러도 세션이 새로 생기지 않는다', () {
      expect(session.start(), isTrue);
      final startedAt = session.startedAt;
      advance(const Duration(minutes: 1));
      expect(session.start(), isFalse);
      expect(session.startedAt, startedAt);
    });

    test('시계가 뒤로 가도 경과 시간이 음수가 되지 않는다', () {
      session.start();
      advance(const Duration(minutes: -3));
      expect(session.elapsed, Duration.zero);
    });
  });

  group('이탈 후보 기록', () {
    void leaveAndReturn({required Duration away}) {
      session.onLifecycle(AppLifecycleState.inactive);
      advance(const Duration(milliseconds: 100));
      session.onLifecycle(AppLifecycleState.hidden);
      session.onLifecycle(AppLifecycleState.paused);
      advance(away);
      session.onLifecycle(AppLifecycleState.hidden);
      session.onLifecycle(AppLifecycleState.inactive);
      session.onLifecycle(AppLifecycleState.resumed);
    }

    test('30초 이탈 후 복귀하면 이탈 시간이 30초로 기록된다 (AC 1)', () {
      session.start();
      advance(const Duration(seconds: 10));
      leaveAndReturn(away: const Duration(seconds: 30));

      final log = session.logs.single;
      expect(log.duration!.inSeconds, inInclusiveRange(29, 31));
      expect(log.leftAt, DateTime(2026, 11, 2, 10, 0, 10));
      expect(session.awaitingReason, same(log));
    });

    test('복귀 시 경과 시간에 이탈한 시간도 포함된다 (AC 1)', () {
      session.start();
      advance(const Duration(seconds: 10));
      leaveAndReturn(away: const Duration(seconds: 30));
      expect(session.elapsed.inSeconds, inInclusiveRange(40, 41));
    });

    test('inactive 만 있고 paused 로 이어지지 않으면 이탈로 기록하지 않는다', () {
      session.start();
      session.onLifecycle(AppLifecycleState.inactive);
      advance(const Duration(seconds: 5));
      session.onLifecycle(AppLifecycleState.resumed);
      expect(session.logs, isEmpty);
      expect(session.awaitingReason, isNull);
    });

    test('세션이 진행 중이 아니면 생명주기를 무시한다', () {
      session.onLifecycle(AppLifecycleState.paused);
      session.onLifecycle(AppLifecycleState.resumed);
      expect(session.logs, isEmpty);
    });

    test('여러 번 이탈하면 각각 기록된다', () {
      session.start();
      leaveAndReturn(away: const Duration(seconds: 20));
      session.skipReason();
      advance(const Duration(minutes: 5));
      leaveAndReturn(away: const Duration(seconds: 40));
      expect(session.logs, hasLength(2));
    });
  });

  group('이탈 사유', () {
    void oneDistraction() {
      session.start();
      session.onLifecycle(AppLifecycleState.paused);
      advance(const Duration(seconds: 30));
      session.onLifecycle(AppLifecycleState.resumed);
    }

    test('사유를 고르지 않고 넘기면 미선택(미확정)으로 남는다 (AC 2)', () {
      oneDistraction();
      session.skipReason();
      expect(session.logs.single.reason, DistractionReason.unselected);
      expect(session.undecidedCount, 1);
      expect(session.confirmedCount, 0);
      expect(session.awaitingReason, isNull);
    });

    test('대기 중이던 기록을 지정해 사유를 주면 세션이 끝난 뒤에도 반영된다', () {
      oneDistraction();
      final log = session.awaitingReason!;
      session.end();
      session.setReason(DistractionReason.shortForm, log: log);
      expect(log.reason, DistractionReason.shortForm);
      expect(session.confirmedCount, 1);
    });

    test('시트가 열린 사이 새 이탈이 생겨도 사유는 지정한 기록에 적용된다', () {
      oneDistraction();
      final first = session.awaitingReason!;
      session.onLifecycle(AppLifecycleState.paused);
      advance(const Duration(seconds: 10));
      session.onLifecycle(AppLifecycleState.resumed);
      final second = session.awaitingReason!;

      session.setReason(DistractionReason.shortForm, log: first);

      expect(first.reason, DistractionReason.shortForm);
      expect(second.reason, DistractionReason.unselected);
      expect(session.awaitingReason, same(second));
    });

    test('확정 이탈 사유는 이탈 횟수에 포함된다', () {
      oneDistraction();
      session.setReason(DistractionReason.shortForm);
      expect(session.confirmedCount, 1);
      expect(session.excludedCount, 0);
    });

    test('공부 관련 앱 사용은 이탈에서 제외되어 별도로 집계된다', () {
      oneDistraction();
      session.setReason(DistractionReason.studyApp);
      expect(session.confirmedCount, 0);
      expect(session.excludedCount, 1);
    });

    test('저장된 기록의 사유를 나중에 바꾸면 집계가 따라 바뀐다', () {
      oneDistraction();
      session.setReason(DistractionReason.shortForm);
      session.changeReason(
        session.logs.single,
        DistractionReason.screenOffOrCall,
      );
      expect(session.confirmedCount, 0);
      expect(session.excludedCount, 1);
    });

    test('세션이 끝난 뒤에도 사유를 바꿀 수 있다', () {
      oneDistraction();
      session.skipReason();
      session.end();
      session.changeReason(session.logs.single, DistractionReason.stuck);
      expect(session.confirmedCount, 1);
    });

    test('기록을 삭제하면 집계와 총 이탈 시간에서 빠진다', () {
      oneDistraction();
      session.setReason(DistractionReason.shortForm);
      session.removeLog(session.logs.single);
      expect(session.logs, isEmpty);
      expect(session.confirmedCount, 0);
      expect(session.totalAway, Duration.zero);
    });

    test('사유를 기다리는 기록을 삭제하면 대기 상태도 해제된다', () {
      oneDistraction();
      session.removeLog(session.logs.single);
      expect(session.awaitingReason, isNull);
    });

    test('총 이탈 시간은 모든 이탈 기록의 합이다', () {
      oneDistraction();
      session.skipReason();
      session.onLifecycle(AppLifecycleState.paused);
      advance(const Duration(seconds: 15));
      session.onLifecycle(AppLifecycleState.resumed);
      expect(session.totalAway, const Duration(seconds: 45));
    });
  });

  group('논리적 날짜 (새벽 4시 기준)', () {
    test('새벽 4시 전은 전날로 계산한다', () {
      expect(logicalDate(DateTime(2026, 11, 2, 3, 59)), DateTime(2026, 11, 1));
      expect(logicalDate(DateTime(2026, 11, 2, 0, 0)), DateTime(2026, 11, 1));
    });

    test('새벽 4시부터는 당일로 계산한다', () {
      expect(logicalDate(DateTime(2026, 11, 2, 4, 0)), DateTime(2026, 11, 2));
      expect(logicalDate(DateTime(2026, 11, 2, 23, 59)), DateTime(2026, 11, 2));
    });

    test('월이 바뀌는 새벽에도 전날로 계산한다', () {
      expect(logicalDate(DateTime(2026, 12, 1, 2, 0)), DateTime(2026, 11, 30));
    });
  });
}
