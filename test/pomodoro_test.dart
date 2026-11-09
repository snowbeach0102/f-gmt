import 'package:flutter_test/flutter_test.dart';
import 'package:f_gmt_main/models/subject.dart';
import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/session/pomodoro.dart';

void main() {
  late DateTime clock;
  late FocusSession session;

  DateTime at(int minutes) =>
      DateTime(2026, 11, 9, 20).add(Duration(minutes: minutes));
  void goTo(int minutes) => clock = at(minutes);

  const plan = PomodoroPlan(
    focus: Duration(minutes: 25),
    rest: Duration(minutes: 5),
  );

  setUp(() {
    clock = at(0);
    session = FocusSession(now: () => clock);
  });

  group('세션 번호와 과목', () {
    test('시작할 때 번호가 정해지고 종료 전에는 기록이 없다', () {
      expect(session.id, isNull);
      expect(session.toRecord(), isNull);

      session.start();
      expect(session.id, isNotNull);
      expect(session.toRecord(), isNull);
    });

    test('종료하면 번호·과목·목표·이탈이 담긴 기록이 된다', () {
      session
        ..setSubject('s1', '수학')
        ..setGoal(const Duration(minutes: 30))
        ..start();
      goTo(10);
      session.startBreak();
      goTo(15);
      session.end();

      final record = session.toRecord()!;
      expect(record.id, session.id);
      expect(record.subjectId, 's1');
      expect(record.subjectName, '수학');
      expect(record.goal, const Duration(minutes: 30));
      expect(record.elapsed, const Duration(minutes: 15));
      expect(record.breakTotal, const Duration(minutes: 5));
      expect(record.focusTime, const Duration(minutes: 10));
    });

    test('새로 시작하면 번호가 바뀐다', () {
      session.start();
      final first = session.id;
      session.end();
      goTo(1);
      session.start();

      expect(session.id, isNot(first));
    });

    test('진행 중에는 과목·포모도로·휴식 제한을 바꾸지 못한다', () {
      session
        ..setSubject('s1', '수학')
        ..start()
        ..setSubject('s2', '영어')
        ..setPomodoro(plan)
        ..setMaxBreak(const Duration(minutes: 10));

      expect(session.subjectId, 's1');
      expect(session.pomodoro, isNull);
      expect(session.maxBreak, isNull);
    });

    test('Subject 는 JSON 으로 저장했다 읽을 수 있다', () {
      const subject = Subject(id: 'a', name: '수학', colorIndex: 2);
      final copy = Subject.fromJson(subject.toJson());
      expect(copy.id, 'a');
      expect(copy.name, '수학');
      expect(copy.colorIndex, 2);
    });
  });

  group('포모도로', () {
    setUp(() {
      session
        ..setPomodoro(plan)
        ..start();
    });

    test('집중 시간을 채우기 전에는 아무 일도 일어나지 않는다', () {
      goTo(24);
      expect(session.tick(), SessionTick.none);
      expect(session.isOnBreak, isFalse);
      expect(session.cycleProgress, closeTo(24 / 25, 0.001));
    });

    test('집중 시간을 채우면 자동으로 휴식이 시작된다', () {
      goTo(25);
      expect(session.tick(), SessionTick.pomodoroBreakStarted);
      expect(session.isOnBreak, isTrue);
      expect(session.isAutoBreak, isTrue);
      expect(session.cycleProgress, closeTo(1, 0.001));
    });

    test('자동 휴식 중에는 진행률이 줄어든다', () {
      goTo(25);
      session.tick();
      goTo(27);
      expect(session.cycleProgress, closeTo(1 - 2 / 5, 0.001));
    });

    test('휴식을 채우면 다시 집중이 시작되고 새 바퀴가 0부터 센다', () {
      goTo(25);
      session.tick();
      goTo(29);
      expect(session.tick(), SessionTick.none);
      goTo(30);
      expect(session.tick(), SessionTick.pomodoroBreakEnded);

      expect(session.isOnBreak, isFalse);
      expect(session.cycleNumber, 2);
      expect(session.cycleFocus, Duration.zero);
      goTo(40);
      expect(session.cycleFocus, const Duration(minutes: 10));
      expect(session.focusTime, const Duration(minutes: 35));
    });

    test('두 번째 바퀴도 같은 간격으로 반복된다', () {
      goTo(25);
      session.tick();
      goTo(30);
      session.tick();
      goTo(54);
      expect(session.tick(), SessionTick.none);
      goTo(55);
      expect(session.tick(), SessionTick.pomodoroBreakStarted);
      expect(session.cycleNumber, 3);
    });

    test('바퀴 안에서 쉰 시간은 집중 시간에 넣지 않는다', () {
      goTo(10);
      session.startBreak();
      goTo(13);
      session.endBreak();
      // 3분을 쉬었으니 집중 25분은 28분째에 채워진다.
      goTo(27);
      expect(session.tick(), SessionTick.none);
      goTo(28);
      expect(session.tick(), SessionTick.pomodoroBreakStarted);
    });

    test('종료하면 자동 휴식도 기록에 남는다', () {
      goTo(25);
      session.tick();
      goTo(27);
      session.end();

      final record = session.toRecord()!;
      expect(record.breaks, hasLength(1));
      expect(record.breakTotal, const Duration(minutes: 2));
      expect(record.focusTime, const Duration(minutes: 25));
    });

    test('포모도로가 꺼져 있으면 진행률이 없고 tick 은 아무것도 안 한다', () {
      session
        ..end()
        ..setPomodoro(null)
        ..start();
      goTo(60);

      expect(session.cycleProgress, isNull);
      expect(session.tick(), SessionTick.none);
    });

    test('종료된 세션에서 tick 은 아무것도 안 한다', () {
      session.end();
      goTo(60);
      expect(session.tick(), SessionTick.none);
    });
  });

  group('수동 휴식 최대 시간', () {
    setUp(() {
      session
        ..setMaxBreak(const Duration(minutes: 10))
        ..start();
    });

    test('최대 시간 전에는 계속 쉰다', () {
      goTo(5);
      session.startBreak();
      goTo(14);
      expect(session.tick(), SessionTick.none);
      expect(session.isOnBreak, isTrue);
    });

    test('최대 시간을 넘으면 휴식이 끝나고 알려 준다', () {
      goTo(5);
      session.startBreak();
      goTo(15);
      expect(session.tick(), SessionTick.breakLimitReached);
      expect(session.isOnBreak, isFalse);
      expect(session.breaks.single.duration, const Duration(minutes: 10));
    });

    test('0 이하로 정하면 제한 없음이다', () {
      session
        ..end()
        ..setMaxBreak(Duration.zero);
      expect(session.maxBreak, isNull);
    });
  });
}
