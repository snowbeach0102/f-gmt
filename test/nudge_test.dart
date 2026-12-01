import 'dart:async';
import 'dart:convert';

import 'package:f_gmt_main/data/study_store.dart';
import 'package:f_gmt_main/models/app_settings.dart';
import 'package:f_gmt_main/models/distraction_log.dart';
import 'package:f_gmt_main/models/nudge_level.dart';
import 'package:f_gmt_main/models/study_record.dart';
import 'package:f_gmt_main/nudge/nudge_platform.dart';
import 'package:f_gmt_main/nudge/nudge_scheduler.dart';
import 'package:f_gmt_main/nudge/nudge_scope.dart';
import 'package:f_gmt_main/platform/screen_events.dart';
import 'package:f_gmt_main/session/focus_session.dart';
import 'package:f_gmt_main/ui/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 안드로이드 대신 무슨 요청이 왔는지만 적어 두는 가짜.
class _FakePlatform implements NudgePlatform {
  final calls = <String>[];
  final shown = <({String title, String body})>[];

  /// '다른 앱 위에 표시' 권한이 허용돼 있는지.
  bool overlayGranted = true;

  @override
  Future<bool> hasOverlayPermission() async => overlayGranted;

  @override
  Future<void> openOverlaySettings() async => calls.add('overlaySettings');

  @override
  Future<void> bringToFront() async => calls.add('front');

  @override
  Future<bool> requestPermission() async {
    calls.add('permission');
    return true;
  }

  @override
  Future<void> startService({
    required String title,
    required String body,
  }) async => calls.add('start');

  @override
  Future<void> stopService() async => calls.add('stop');

  @override
  Future<void> show({required String title, required String body}) async {
    calls.add('show');
    shown.add((title: title, body: body));
  }

  @override
  Future<void> cancel() async => calls.add('cancel');

  int count(String call) => calls.where((c) => c == call).length;
}

/// 시간이 저절로 흐르지 않고, 테스트가 [fire] 로 직접 울리는 가짜 타이머.
class _FakeTimer implements Timer {
  _FakeTimer(this.delay, this._callback);

  final Duration delay;
  final void Function() _callback;
  bool cancelled = false;
  bool fired = false;

  void fire() {
    if (cancelled || fired) return;
    fired = true;
    _callback();
  }

  @override
  void cancel() => cancelled = true;

  @override
  bool get isActive => !cancelled && !fired;

  @override
  int get tick => fired ? 1 : 0;
}

void main() {
  settingsTests();
  late DateTime clock;
  late FocusSession session;
  late _FakePlatform platform;
  late List<_FakeTimer> timers;
  late NudgeScheduler nudge;

  void advance(Duration d) => clock = clock.add(d);

  void sync([NudgeLevel level = NudgeLevel.notify]) =>
      nudge.sync(session: session, level: level);

  void leaveApp() {
    session.onLifecycle(AppLifecycleState.inactive);
    session.onLifecycle(AppLifecycleState.hidden);
    session.onLifecycle(AppLifecycleState.paused);
  }

  List<_FakeTimer> active() => timers.where((t) => t.isActive).toList();

  setUp(() {
    clock = DateTime(2026, 11, 16, 10);
    session = FocusSession(now: () => clock);
    platform = _FakePlatform();
    timers = [];
    nudge = NudgeScheduler(
      platform: platform,
      now: () => clock,
      timer: (delay, callback) {
        final timer = _FakeTimer(delay, callback);
        timers.add(timer);
        return timer;
      },
    );
  });

  group('공부 중 알림(포그라운드 서비스)', () {
    test('공부를 시작하면 서비스를 켜고 알림 권한을 한 번 묻는다', () async {
      session.start();
      sync();
      await pumpEventQueue();

      expect(platform.calls, ['start', 'permission']);

      sync();
      sync();
      await pumpEventQueue();
      expect(platform.count('start'), 1);
      expect(platform.count('permission'), 1);
    });

    test('세션이 끝나면 서비스를 끈다', () async {
      session.start();
      sync();
      session.end();
      sync();
      await pumpEventQueue();

      expect(platform.count('stop'), 1);
    });

    test('강도를 끄면 서비스도 알림도 없다', () async {
      session.start();
      sync(NudgeLevel.off);
      leaveApp();
      sync(NudgeLevel.off);
      await pumpEventQueue();

      expect(platform.calls, isEmpty);
      expect(timers, isEmpty);
    });

    test('진행 중에 강도를 끄면 서비스를 끄고 예약한 알림을 거둔다', () async {
      session.start();
      leaveApp();
      sync();
      expect(active(), hasLength(2));

      sync(NudgeLevel.off);
      await pumpEventQueue();

      expect(active(), isEmpty);
      expect(platform.count('stop'), 1);
      expect(platform.count('cancel'), 1);
    });
  });

  group('질문 알림 예약', () {
    test('앱을 떠나면 3분과 10분 뒤로 알림을 예약한다', () {
      session.start();
      advance(const Duration(minutes: 5));
      leaveApp();
      sync();

      expect(timers.map((t) => t.delay), [
        const Duration(minutes: 3),
        const Duration(minutes: 10),
      ]);
    });

    test('알림은 시각이 되면 비난하지 않는 질문으로 뜬다', () {
      session.start();
      leaveApp();
      sync();

      timers[0].fire();
      expect(platform.shown.single.title, '지금 하는 게 계획에 있던 건가요?');
      expect(platform.shown.single.body, '공부하던 중이었어요. 준비되면 돌아와요.');

      timers[1].fire();
      expect(platform.shown.last.title, '아직 돌아오지 않았어요');
      expect(platform.shown.last.body, '지금 할 첫 한 가지만 정해 볼까요?');
    });

    test('이번에 할 일을 적었다면 알림에 보여 준다', () {
      session.setGoalText('수학 3단원 풀기');
      session.start();
      leaveApp();
      sync();

      timers[0].fire();
      timers[1].fire();

      expect(platform.shown[0].body, '이번에 할 일: 수학 3단원 풀기');
      expect(platform.shown[1].body, contains('이번에 할 일: 수학 3단원 풀기'));
      expect(platform.shown[1].body, contains('지금 할 첫 한 가지만 정해 볼까요?'));
    });

    test('돌아오면 예약한 알림을 거두고 떠 있는 알림을 지운다', () async {
      session.start();
      leaveApp();
      sync();
      timers[0].fire();

      advance(const Duration(minutes: 4));
      session.onLifecycle(AppLifecycleState.resumed);
      sync();
      await pumpEventQueue();

      expect(active(), isEmpty);
      expect(timers[1].cancelled, isTrue);
      expect(platform.count('cancel'), 1);
    });

    test('같은 이탈에서 여러 번 맞춰도 한 번만 예약한다', () {
      session.start();
      leaveApp();
      sync();
      sync();
      sync();

      expect(timers, hasLength(2));
    });

    test('inactive 만으로는 예약하지 않는다', () {
      session.start();
      session.onLifecycle(AppLifecycleState.inactive);
      sync();

      expect(timers, isEmpty);
    });

    test('휴식 중에는 예약하지 않는다', () {
      session.start();
      session.startBreak();
      leaveApp();
      sync();

      expect(timers, isEmpty);
    });

    test('세션이 끝나면 예약한 알림을 거둔다', () {
      session.start();
      leaveApp();
      sync();

      session.end();
      sync();

      expect(active(), isEmpty);
    });

    test('이미 떠난 지 오래된 이탈(복구 직후)은 지난 알림을 곧바로 띄운다', () {
      session.start();
      leaveApp();
      advance(const Duration(minutes: 4));
      sync();

      expect(timers[0].delay, Duration.zero);
      expect(timers[1].delay, const Duration(minutes: 6));
    });

    test('화면이 꺼져 있는 동안은 이탈이 없으니 예약하지 않는다', () {
      session.start();
      session.onScreen(ScreenEvent.off);
      leaveApp();
      advance(const Duration(minutes: 20));
      sync();

      expect(timers, isEmpty);
    });
  });

  group('복귀 미션 (알림+미션)', () {
    void startAway({String? goal = '수학 3단원 풀기'}) {
      session.setGoalText(goal);
      session.start();
      leaveApp();
    }

    test('3분이 되면 알림 대신 미션을 시작하고 앱을 앞으로 끌어온다', () async {
      startAway();
      var started = 0;
      nudge.onMission = () {
        started++;
        return session.beginMission();
      };
      sync(NudgeLevel.notifyMission);

      timers[0].fire();
      await pumpEventQueue();

      expect(started, 1);
      expect(session.missionPending, isTrue);
      expect(platform.count('front'), 1);
      expect(platform.shown, isEmpty);
    });

    test('미션을 시작해도 10분 알림은 그대로 온다', () async {
      startAway();
      nudge.onMission = session.beginMission;
      sync(NudgeLevel.notifyMission);

      timers[0].fire();
      await pumpEventQueue();
      timers[1].fire();
      await pumpEventQueue();

      expect(platform.shown.single.title, '아직 돌아오지 않았어요');
    });

    test('권한이 없으면 미션 대신 질문 알림을 보낸다', () async {
      startAway();
      platform.overlayGranted = false;
      nudge.onMission = session.beginMission;
      sync(NudgeLevel.notifyMission);

      timers[0].fire();
      await pumpEventQueue();

      expect(session.missionPending, isFalse);
      expect(platform.count('front'), 0);
      expect(platform.shown.single.title, '지금 하는 게 계획에 있던 건가요?');
    });

    test('이번에 할 일이 비어 있으면 미션 대신 질문 알림을 보낸다', () async {
      startAway(goal: null);
      nudge.onMission = session.beginMission;
      sync(NudgeLevel.notifyMission);

      timers[0].fire();
      await pumpEventQueue();

      expect(session.missionPending, isFalse);
      expect(platform.count('front'), 0);
      expect(platform.shown.single.title, '지금 하는 게 계획에 있던 건가요?');
    });

    test('"알림만"이면 이번에 할 일이 있고 권한이 있어도 미션을 시작하지 않는다', () async {
      startAway();
      nudge.onMission = session.beginMission;
      sync(NudgeLevel.notify);

      timers[0].fire();
      await pumpEventQueue();

      expect(session.missionPending, isFalse);
      expect(platform.count('front'), 0);
      expect(platform.shown, hasLength(1));
    });

    test('권한을 확인하는 사이 돌아왔다면 아무것도 하지 않는다', () async {
      startAway();
      nudge.onMission = session.beginMission;
      sync(NudgeLevel.notifyMission);

      timers[0].fire();
      // 권한 확인이 끝나기 전에 사용자가 돌아와서 예약이 거두어졌다.
      session.onLifecycle(AppLifecycleState.resumed);
      sync(NudgeLevel.notifyMission);
      await pumpEventQueue();

      expect(platform.count('front'), 0);
      expect(platform.shown, isEmpty);
      expect(session.missionPending, isFalse);
    });

    test('강도를 바꾸면 같은 이탈이라도 다시 예약한다', () {
      startAway();
      sync(NudgeLevel.notify);
      expect(active(), hasLength(2));

      sync(NudgeLevel.notifyMission);

      expect(timers, hasLength(4));
      expect(active(), hasLength(2));
    });

    test('미션을 하는 동안 앱이 앞으로 와도 이탈이 닫히지 않는다', () {
      startAway();
      advance(const Duration(minutes: 3));
      expect(session.beginMission(), isTrue);

      session.onLifecycle(AppLifecycleState.resumed);

      expect(session.logs, isEmpty);
      expect(session.missionPending, isTrue);
      expect(session.awaitingReason, isNull);
    });

    test('미션을 마친 순간에 이탈이 끝나고 미션을 마친 것으로 기록된다', () {
      startAway();
      advance(const Duration(minutes: 3));
      session.beginMission();
      session.onLifecycle(AppLifecycleState.resumed);
      advance(const Duration(seconds: 25));

      session.finishMission(done: true);

      final log = session.logs.single;
      expect(log.duration, const Duration(minutes: 3, seconds: 25));
      expect(log.missionDone, isTrue);
      expect(session.missionPending, isFalse);
      expect(session.awaitingReason, same(log));
    });

    test('건너뛰면 건너뛴 순간에 이탈이 끝나고 미션은 안 한 것으로 기록된다', () {
      startAway();
      advance(const Duration(minutes: 3));
      session.beginMission();
      advance(const Duration(seconds: 12));

      session.finishMission(done: false);

      final log = session.logs.single;
      expect(log.duration, const Duration(minutes: 3, seconds: 12));
      expect(log.missionDone, isFalse);
    });

    test('앱을 떠나 있지 않으면 미션을 시작할 수 없다', () {
      session.setGoalText('수학');
      session.start();

      expect(session.beginMission(), isFalse);
      expect(session.missionPending, isFalse);
    });

    test('미션을 기다리다 화면이 꺼지면 꺼진 시각에 이탈이 끝난다', () {
      startAway();
      advance(const Duration(minutes: 3));
      session.beginMission();
      advance(const Duration(seconds: 30));

      session.onScreen(ScreenEvent.off);

      expect(session.missionPending, isFalse);
      expect(session.logs.single.duration, const Duration(minutes: 3, seconds: 30));
      expect(session.logs.single.missionDone, isFalse);
    });

    test('세션을 끝내면 미션 대기도 사라진다', () {
      startAway();
      session.beginMission();

      session.end();

      expect(session.missionPending, isFalse);
    });

    test('미션 완료 표시는 JSON 왕복에서 유지되고 옛 기록(항목 없음)은 false 로 읽는다', () {
      startAway();
      session.beginMission();
      session.finishMission(done: true);
      final json = session.logs.single.toJson();

      expect(DistractionLog.fromJson(json).missionDone, isTrue);
      expect(DistractionLog.fromJson(json..remove('missionDone')).missionDone, isFalse);
    });
  });

  group('이번에 할 일 한 줄', () {
    test('공백뿐이면 없는 것으로 보고 앞뒤 공백은 지운다', () {
      session.setGoalText('   ');
      expect(session.goalText, isNull);

      session.setGoalText('  영어 단어 30개  ');
      expect(session.goalText, '영어 단어 30개');
    });

    test('시작할 때의 값이 고정되고 진행 중에는 바꾸지 못한다', () {
      session.setGoalText('수학');
      session.start();
      session.setGoalText('영어');

      expect(session.goalText, '수학');
    });

    test('저장 기록에 남고 진행 중 스냅샷으로 복구된다', () {
      session.setGoalText('수학 3단원');
      session.start();
      final snapshot =
          jsonDecode(jsonEncode(session.toSnapshot())) as Map<String, dynamic>;

      final restored = FocusSession(now: () => clock);
      expect(restored.restore(snapshot), RestoreOutcome.resumed);
      expect(restored.goalText, '수학 3단원');

      session.end();
      expect(session.toRecord()!.goalText, '수학 3단원');
    });

    test('기록 JSON 왕복에서 유지되고, 옛 기록(항목 없음)도 읽는다', () {
      final record = StudyRecord(
        id: '1',
        startedAt: DateTime(2026, 11, 16, 9),
        endedAt: DateTime(2026, 11, 16, 10),
        goalText: '수학 3단원',
      );
      final copy = StudyRecord.fromJson(
        jsonDecode(jsonEncode(record.toJson())) as Map<String, dynamic>,
      );
      expect(copy.goalText, '수학 3단원');

      final old = record.toJson()..remove('goalText');
      expect(StudyRecord.fromJson(old).goalText, isNull);
    });

    test('사유나 과목을 고쳐도 저장된 기록의 한 줄이 사라지지 않는다', () {
      final store = StudyStore();
      store.upsertRecord(
        StudyRecord(
          id: '1',
          startedAt: DateTime(2026, 11, 16, 9),
          endedAt: DateTime(2026, 11, 16, 10),
          goalText: '수학 3단원',
        ),
      );

      store.updateRecordLogs('1', const []);
      expect(store.records.single.goalText, '수학 3단원');

      store.changeRecordSubject('1', null);
      expect(store.records.single.goalText, '수학 3단원');
    });
  });

  group('알림 강도 설정', () {
    test('기본값은 알림만이다', () {
      expect(const AppSettings().nudgeLevel, NudgeLevel.notify);
    });

    test('JSON 왕복에서 유지된다', () {
      final settings = const AppSettings().copyWith(nudgeLevel: NudgeLevel.off);
      final copy = AppSettings.fromJson(
        jsonDecode(jsonEncode(settings.toJson())) as Map<String, dynamic>,
      );
      expect(copy.nudgeLevel, NudgeLevel.off);
    });

    test('옛 설정(항목 없음)이나 모르는 값은 기본값으로 읽는다', () {
      final old = const AppSettings().toJson()..remove('nudgeLevel');
      expect(AppSettings.fromJson(old).nudgeLevel, NudgeLevel.notify);

      final odd = const AppSettings().toJson()..['nudgeLevel'] = 'mission9';
      expect(AppSettings.fromJson(odd).nudgeLevel, NudgeLevel.notify);
    });
  });
}

/// 설정 화면: 알림 강도와 '다른 앱 위에 표시' 권한 안내.
void settingsTests() {
  Future<_FakePlatform> pumpSettings(
    WidgetTester tester,
    StudyStore store, {
    required bool granted,
  }) async {
    final platform = _FakePlatform()..overlayGranted = granted;
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      NudgeScope(
        platform: platform,
        child: MaterialApp(home: SettingsPage(store: store)),
      ),
    );
    await tester.pumpAndSettle();
    return platform;
  }

  group('설정: 알림 강도', () {
    testWidgets('끄기·알림만·알림+미션 세 가지가 있고 고르면 저장된다', (tester) async {
      final store = StudyStore();
      await pumpSettings(tester, store, granted: true);

      expect(find.text('끄기'), findsOneWidget);
      expect(find.text('알림만'), findsOneWidget);
      expect(find.text('알림+미션'), findsOneWidget);
      expect(store.settings.nudgeLevel, NudgeLevel.notify);

      await tester.tap(find.text('끄기'));
      await tester.pumpAndSettle();
      expect(store.settings.nudgeLevel, NudgeLevel.off);
    });

    testWidgets('알림+미션을 고르면 권한이 있을 때 대화창 없이 허용 안내가 보인다', (tester) async {
      final store = StudyStore();
      final platform = await pumpSettings(tester, store, granted: true);

      await tester.tap(find.text('알림+미션'));
      await tester.pumpAndSettle();

      expect(store.settings.nudgeLevel, NudgeLevel.notifyMission);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('권한이 허용돼 있어요'), findsOneWidget);
      expect(platform.count('overlaySettings'), 0);
    });

    testWidgets('권한이 없으면 이유를 설명하고, 설정 열기를 누르면 설정 화면으로 보낸다', (tester) async {
      final store = StudyStore();
      final platform = await pumpSettings(tester, store, granted: false);

      await tester.tap(find.text('알림+미션'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('허용하지 않으면 알림만 보내요'), findsOneWidget);
      // 허용하지 않아도 강도는 저장된다(권한이 없는 동안은 알림만 보낸다).
      expect(store.settings.nudgeLevel, NudgeLevel.notifyMission);

      await tester.tap(find.text('설정 열기'));
      await tester.pumpAndSettle();

      expect(platform.count('overlaySettings'), 1);
      expect(find.textContaining('지금은 알림만 보내요'), findsOneWidget);
    });

    testWidgets('설명 대화창에서 취소하면 설정으로 보내지 않는다', (tester) async {
      final store = StudyStore();
      final platform = await pumpSettings(tester, store, granted: false);

      await tester.tap(find.text('알림+미션'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();

      expect(platform.count('overlaySettings'), 0);
      expect(find.text('권한 허용하러 가기'), findsOneWidget);
    });
  });
}
