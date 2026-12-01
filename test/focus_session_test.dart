import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:f_gmt_main/core/logical_day.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/platform/screen_events.dart';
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

  group('화면 꺼짐은 이탈이 아니다', () {
    void leaveApp() {
      session.onLifecycle(AppLifecycleState.inactive);
      session.onLifecycle(AppLifecycleState.hidden);
      session.onLifecycle(AppLifecycleState.paused);
    }

    test('앱을 보다가 화면이 꺼지면(생명주기가 먼저 와도) 이탈로 기록하지 않는다', () {
      session.start();
      advance(const Duration(minutes: 5));
      leaveApp();
      advance(const Duration(milliseconds: 200));
      session.onScreen(ScreenEvent.off);
      advance(const Duration(minutes: 10));
      session.onScreen(ScreenEvent.on);
      session.onScreen(ScreenEvent.present);
      session.onLifecycle(AppLifecycleState.resumed);

      expect(session.logs, isEmpty);
      expect(session.awaitingReason, isNull);
    });

    test('화면 꺼짐 신호가 먼저 와도 이탈로 기록하지 않는다', () {
      session.start();
      session.onScreen(ScreenEvent.off);
      leaveApp();
      advance(const Duration(minutes: 10));
      session.onLifecycle(AppLifecycleState.resumed);

      expect(session.logs, isEmpty);
      expect(session.awaitingReason, isNull);
    });

    test('홈 버튼으로 나가 있다가 화면이 꺼지면 꺼진 시각까지만 이탈이다', () {
      session.start();
      advance(const Duration(minutes: 2));
      leaveApp();
      advance(const Duration(seconds: 40));
      session.onScreen(ScreenEvent.off);

      expect(session.logs, hasLength(1));
      expect(session.logs.single.duration, const Duration(seconds: 40));
      expect(session.awaitingReason, same(session.logs.single));

      // 화면이 꺼져 있던 10분은 이탈에 넣지 않는다.
      advance(const Duration(minutes: 10));
      session.onLifecycle(AppLifecycleState.resumed);
      expect(session.logs, hasLength(1));
      expect(session.totalAway, const Duration(seconds: 40));
    });

    test('화면이 꺼졌다 켜진 뒤 잠금을 풀고도 앱으로 돌아오지 않으면 그때부터 다시 이탈이다', () {
      session.start();
      leaveApp();
      advance(const Duration(milliseconds: 100));
      session.onScreen(ScreenEvent.off);
      advance(const Duration(minutes: 10));
      session.onScreen(ScreenEvent.on);
      advance(const Duration(seconds: 5));
      session.onScreen(ScreenEvent.present);
      advance(const Duration(minutes: 3));
      session.onLifecycle(AppLifecycleState.resumed);

      expect(session.logs, hasLength(1));
      expect(session.logs.single.duration, const Duration(minutes: 3));
    });

    test('잠금을 푼 직후 앱으로 돌아오면 이탈이 아니다', () {
      session.start();
      leaveApp();
      advance(const Duration(milliseconds: 100));
      session.onScreen(ScreenEvent.off);
      advance(const Duration(minutes: 1));
      session.onScreen(ScreenEvent.present);
      advance(const Duration(milliseconds: 400));
      session.onLifecycle(AppLifecycleState.resumed);

      expect(session.logs, isEmpty);
      expect(session.awaitingReason, isNull);
    });

    test('화면이 켜져 있는 채로 앱을 나가면 지금처럼 이탈이다', () {
      session.start();
      leaveApp();
      advance(const Duration(seconds: 30));
      session.onLifecycle(AppLifecycleState.resumed);

      expect(session.logs.single.duration, const Duration(seconds: 30));
    });

    test('화면 신호는 세션이 진행 중이 아니어도 탈이 나지 않고, 새 세션은 잠금 없이 시작한다', () {
      session.onScreen(ScreenEvent.off);
      session.start();
      leaveApp();
      advance(const Duration(seconds: 20));
      session.onLifecycle(AppLifecycleState.resumed);

      expect(session.logs.single.duration, const Duration(seconds: 20));
    });
  });

  group('진행 중 세션 저장·복구', () {
    /// 저장소에 글자로 들어갔다 나오는 것까지 거친 스냅샷.
    Map<String, dynamic> saved(FocusSession s) =>
        jsonDecode(jsonEncode(s.toSnapshot())) as Map<String, dynamic>;

    FocusSession reopened() => FocusSession(now: () => clock);

    test('진행 중이 아니면 스냅샷이 없다', () {
      expect(session.toSnapshot(), isNull);
      session.start();
      expect(session.toSnapshot(), isNotNull);
      session.end();
      expect(session.toSnapshot(), isNull);
    });

    test('복구하면 시작 시각과 목표·이탈 기록이 이어지고 경과 시간이 계속 흐른다', () {
      session.setGoal(const Duration(minutes: 25));
      session.start();
      advance(const Duration(minutes: 10));
      session.onLifecycle(AppLifecycleState.paused);
      advance(const Duration(seconds: 30));
      session.onLifecycle(AppLifecycleState.resumed);
      session.setReason(DistractionReason.shortForm);
      final snapshot = saved(session);

      advance(const Duration(minutes: 5));
      final restored = reopened();
      expect(restored.restore(snapshot), RestoreOutcome.resumed);

      expect(restored.isRunning, isTrue);
      expect(restored.id, session.id);
      expect(restored.goal, const Duration(minutes: 25));
      expect(restored.logs, hasLength(1));
      expect(restored.logs.single.reason, DistractionReason.shortForm);
      expect(restored.elapsed, const Duration(minutes: 15, seconds: 30));
      expect(restored.awaitingReason, isNull);
    });

    test('이탈 중에 앱이 꺼졌다면 꺼져 있던 시간이 이탈로 기록되고 사유를 기다린다', () {
      session.start();
      advance(const Duration(minutes: 3));
      session.onLifecycle(AppLifecycleState.paused);
      final snapshot = saved(session);

      advance(const Duration(minutes: 20));
      final restored = reopened();
      expect(restored.restore(snapshot), RestoreOutcome.resumed);

      expect(restored.logs, hasLength(1));
      expect(restored.logs.single.duration, const Duration(minutes: 20));
      expect(restored.logs.single.reason, DistractionReason.unselected);
      expect(restored.awaitingReason, same(restored.logs.single));
    });

    test('휴식 중에 앱이 꺼졌다면 이탈을 만들지 않고 휴식이 이어진다', () {
      session.start();
      advance(const Duration(minutes: 3));
      session.startBreak();
      final snapshot = saved(session);

      advance(const Duration(minutes: 2));
      final restored = reopened();
      expect(restored.restore(snapshot), RestoreOutcome.resumed);

      expect(restored.isOnBreak, isTrue);
      expect(restored.logs, isEmpty);
      expect(restored.currentBreak, const Duration(minutes: 2));
    });

    test('3시간이 넘게 지났으면 마지막 저장 시각에 끝난 세션이 되고 돌아오지 못한 이탈은 버린다', () {
      session.start();
      advance(const Duration(minutes: 40));
      session.onLifecycle(AppLifecycleState.paused);
      final snapshot = saved(session);
      final savedAt = clock;

      advance(const Duration(hours: 5));
      final restored = reopened();
      expect(restored.restore(snapshot), RestoreOutcome.autoEnded);

      expect(restored.state, SessionState.ended);
      expect(restored.logs, isEmpty);
      expect(restored.awaitingReason, isNull);
      final record = restored.toRecord()!;
      expect(record.endedAt, savedAt);
      expect(record.elapsed, const Duration(minutes: 40));
    });

    test('정확히 3시간이면 아직 이어 간다', () {
      session.start();
      final snapshot = saved(session);
      advance(const Duration(hours: 3));
      expect(reopened().restore(snapshot), RestoreOutcome.resumed);
    });

    test('읽을 수 없는 스냅샷이면 세션을 건드리지 않는다', () {
      final restored = reopened();
      expect(restored.restore({'id': 7}), RestoreOutcome.none);
      expect(restored.state, SessionState.idle);
    });

    test('이미 진행 중인 세션에는 복구하지 않는다', () {
      session.start();
      final snapshot = saved(session);
      expect(session.restore(snapshot), RestoreOutcome.none);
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
