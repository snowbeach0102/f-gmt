import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:f_gmt_main/models/distraction_reason.dart';
import 'package:f_gmt_main/session/coaching.dart';
import 'package:f_gmt_main/session/focus_session.dart';

void main() {
  late DateTime clock;
  late FocusSession session;

  DateTime at(int minutes) =>
      DateTime(2026, 11, 9, 20).add(Duration(minutes: minutes));

  void leave(int minutesIn, Duration away, DistractionReason reason) {
    clock = at(minutesIn);
    session.onLifecycle(AppLifecycleState.inactive);
    session.onLifecycle(AppLifecycleState.paused);
    clock = clock.add(away);
    session.onLifecycle(AppLifecycleState.resumed);
    session.setReason(reason);
  }

  CoachingTip? finishAt(int minutes) {
    clock = at(minutes);
    session.end();
    return coachingFor(session.summary!);
  }

  setUp(() {
    clock = at(0);
    session = FocusSession(now: () => clock)..start();
  });

  group('처방 카드', () {
    test('가장 많은 확정 이탈 사유에 맞는 제안을 준다', () {
      leave(5, const Duration(minutes: 1), DistractionReason.stuck);
      leave(10, const Duration(minutes: 1), DistractionReason.shortForm);
      leave(15, const Duration(minutes: 1), DistractionReason.shortForm);

      final tip = finishAt(30)!;
      expect(tip.message, contains('숏폼·SNS'));
      expect(tip.isPraise, isFalse);
    });

    for (final entry in {
      DistractionReason.shortForm: '손이 닿지 않는 곳',
      DistractionReason.messenger: '알림을 잠깐 꺼',
      DistractionReason.stuck: '질문만 메모',
      DistractionReason.otherDistraction: '구체적으로',
    }.entries) {
      test('${entry.key.label} 이탈이 가장 많으면 해당 제안이 나온다', () {
        leave(5, const Duration(minutes: 1), entry.key);

        expect(finishAt(30)!.message, contains(entry.value));
      });
    }

    test('제외 이탈은 처방 대상이 아니다', () {
      leave(5, const Duration(minutes: 1), DistractionReason.studyApp);
      leave(10, const Duration(minutes: 1), DistractionReason.studyApp);
      leave(15, const Duration(minutes: 1), DistractionReason.stuck);

      expect(finishAt(30)!.message, contains('질문만 메모'));
    });

    test('이탈 한 번이 5분 이상 걸리면 계획 휴식을 함께 권한다', () {
      leave(5, const Duration(minutes: 6), DistractionReason.shortForm);

      final tip = finishAt(30)!;
      expect(tip.extra, contains('휴식 버튼'));
    });

    test('빨리 돌아왔다면 휴식 제안은 붙지 않는다', () {
      leave(5, const Duration(minutes: 2), DistractionReason.shortForm);

      expect(finishAt(30)!.extra, isNull);
    });

    test('이탈 없이 5분 이상 집중했으면 칭찬한다', () {
      final tip = finishAt(20)!;
      expect(tip.isPraise, isTrue);
      expect(tip.extra, isNull);
    });

    test('이탈 없이 너무 짧게 끝난 세션은 아무것도 보여 주지 않는다', () {
      expect(finishAt(2), isNull);
    });

    test('확정 이탈이 없고 제외 이탈만 있어도 칭찬 기준은 집중 구간이다', () {
      leave(3, const Duration(minutes: 1), DistractionReason.studyApp);

      expect(finishAt(20)!.isPraise, isTrue);
    });
  });
}
