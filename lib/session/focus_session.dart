import 'package:flutter/widgets.dart';

import '../models/break_span.dart';
import '../models/distraction_log.dart';
import '../models/distraction_reason.dart';
import '../models/study_record.dart';
import '../platform/screen_events.dart';
import 'pomodoro.dart';
import 'session_summary.dart';

typedef Now = DateTime Function();

enum SessionState { idle, running, ended }

/// 저장해 둔 진행 중 세션을 되살린 결과.
enum RestoreOutcome {
  /// 되살릴 것이 없거나 저장된 내용을 읽을 수 없었다.
  none,

  /// 진행 중인 세션으로 이어 갔다.
  resumed,

  /// 너무 오래돼서, 마지막으로 저장된 시각에 끝난 것으로 처리했다.
  autoEnded,
}

/// 앱이 꺼진 뒤 이 시간보다 오래 지났으면 세션을 이어 가지 않고 끝낸다.
const Duration staleSessionAge = Duration(hours: 3);

/// 화면이 꺼지면서 앱이 화면 밖으로 간 것인지 가르는 시간. 앱 생명주기와 화면 꺼짐 신호는
/// 거의 동시에 오지만 순서가 뒤바뀔 수 있어서, 이 안에 겹치면 화면 꺼짐 때문으로 본다.
const Duration screenOffGrace = Duration(milliseconds: 1500);

/// 잠금을 풀자마자 앱으로 돌아온 경우(신호 순서가 뒤바뀐 경우)를 이탈로 세지 않는 시간.
const Duration unlockGrace = Duration(seconds: 3);

/// 집중 세션 하나의 상태.
///
/// 경과 시간은 틱을 세지 않고 `시작 시각`과 `현재 시각`의 차이로 계산한다.
/// 앱이 백그라운드에 있어도 복귀 즉시 실제 경과 시간이 표시된다.
class FocusSession extends ChangeNotifier {
  FocusSession({Now? now}) : _now = now ?? DateTime.now;

  final Now _now;
  SessionState _state = SessionState.idle;
  DateTime? _startedAt;
  DateTime? _endedAt;

  /// 화면이 비활성(inactive)이 된 시각. paused 로 이어지면 이탈 시작 시각으로 쓴다.
  DateTime? _inactiveAt;
  DistractionLog? _openLog;

  /// 앱 생명주기의 가장 최근 상태. 모르면 null(앱 안에서 시작했으니 앞에 있는 것으로 본다).
  AppLifecycleState? _lifecycle;

  /// 화면이 꺼져 있거나 잠겨 있는 동안 true. 이때 앱이 화면 밖으로 가도 이탈이 아니다.
  bool _locked = false;

  /// 열려 있는 이탈 후보가 "잠금을 푼 뒤에도 앱으로 돌아오지 않아서" 생긴 것인지.
  bool _openFromUnlock = false;

  /// 복귀 미션을 기다리는 중. 이 동안에는 앱이 앞으로 돌아와도(앱이 스스로 끌어온 경우 포함)
  /// 이탈을 닫지 않고, 사용자가 미션을 마치거나 건너뛴 순간에 닫는다.
  bool _missionHold = false;
  DistractionLog? _awaitingReason;
  final List<DistractionLog> _logs = [];

  /// 목표 집중 시간. null 이면 목표 없이 잰다. 진행 중에는 바꾸지 못한다.
  Duration? _goal;

  /// 끝난 휴식들과, 지금 진행 중인 휴식의 시작 시각.
  final List<BreakSpan> _breaks = [];
  DateTime? _breakStartedAt;

  /// 세션 번호. 시작할 때 정해지며 저장된 기록·메모와 이어 주는 열쇠다.
  String? _id;

  /// 공부 시작 전에 고른 과목. 진행 중에는 바꾸지 못한다.
  String? _subjectId;
  String? _subjectName;

  /// 시작하는 순간의 목표·과목. 끝난 뒤에 칩을 눌러 바꿔도 저장된 기록은 그대로여야 해서 따로 둔다.
  Duration? _runGoal;
  String? _runSubjectId;
  String? _runSubjectName;

  /// 공부 시작 전에 적는 "이번에 할 일" 한 줄. 비워도 시작할 수 있다. 진행 중에는 바꾸지 못한다.
  String? _goalText;
  String? _runGoalText;

  /// 포모도로 계획과 수동 휴식의 최대 시간. 진행 중에는 바꾸지 못한다.
  PomodoroPlan? _pomodoro;
  Duration? _maxBreak;

  /// 지금 휴식이 포모도로가 자동으로 시작한 것인지.
  bool _breakIsAuto = false;

  /// 끝낸 포모도로 집중 횟수, 그리고 현재 바퀴가 시작될 때의 집중 시간.
  int _cycles = 0;
  Duration _cycleBase = Duration.zero;

  String? get id => _id;

  /// 이번에 할 일 한 줄. 진행 중이거나 끝난 세션에서는 시작할 때의 값이다. 없으면 null.
  String? get goalText => _state == SessionState.idle ? _goalText : _runGoalText;

  /// 지금 앱을 떠나 있다면 떠난 시각. 앱 안에 있거나 이탈 중이 아니면 null.
  DateTime? get awaySince => _openLog?.leftAt;

  /// 복귀 미션을 해야 하는 상태인지. 화면이 이걸 보고 미션 화면을 띄운다.
  bool get missionPending => _missionHold && isRunning && _openLog != null;

  String? get subjectId => _subjectId;
  String? get subjectName => _subjectName;
  PomodoroPlan? get pomodoro => _pomodoro;
  Duration? get maxBreak => _maxBreak;

  /// 지금 휴식이 포모도로의 자동 휴식인지.
  bool get isAutoBreak => isOnBreak && _breakIsAuto;

  /// 몇 번째 집중 바퀴인지 (1부터).
  int get cycleNumber => _cycles + 1;

  /// 현재 바퀴에서 집중한 시간.
  Duration get cycleFocus {
    final span = focusTime - _cycleBase;
    return span.isNegative ? Duration.zero : span;
  }

  /// 포모도로 진행률 (0~1). 집중 중에는 차오르고, 자동 휴식 중에는 줄어든다.
  /// 포모도로가 꺼져 있으면 null.
  double? get cycleProgress {
    final plan = _pomodoro;
    if (plan == null) return null;
    if (isAutoBreak) {
      final left = 1 - currentBreak.inMilliseconds / plan.rest.inMilliseconds;
      return left.clamp(0.0, 1.0);
    }
    return (cycleFocus.inMilliseconds / plan.focus.inMilliseconds).clamp(
      0.0,
      1.0,
    );
  }

  SessionState get state => _state;
  bool get isRunning => _state == SessionState.running;
  bool get isOnBreak => _breakStartedAt != null;
  DateTime? get startedAt => _startedAt;
  List<DistractionLog> get logs => List.unmodifiable(_logs);
  List<BreakSpan> get breaks => List.unmodifiable(_breaks);
  Duration? get goal => _goal;

  /// 진행 중인 휴식이 시작된 뒤 지난 시간. 휴식 중이 아니면 0.
  Duration get currentBreak {
    final start = _breakStartedAt;
    if (start == null) return Duration.zero;
    final span = _now().difference(start);
    return span.isNegative ? Duration.zero : span;
  }

  /// 이번 세션의 휴식 시간 합계 (진행 중인 휴식 포함).
  Duration get breakTotal =>
      _breaks.fold(currentBreak, (sum, span) => sum + span.duration);

  /// 휴식을 뺀 시간. 화면의 타이머와 목표 진행률은 이 값을 쓴다.
  Duration get focusTime {
    final focus = elapsed - breakTotal;
    return focus.isNegative ? Duration.zero : focus;
  }

  /// 목표 대비 진행률 (0~1). 목표가 없으면 null.
  double? get progress {
    final goal = _goal;
    if (goal == null) return null;
    return (focusTime.inMilliseconds / goal.inMilliseconds).clamp(0.0, 1.0);
  }

  bool get goalReached {
    final goal = _goal;
    return goal != null && focusTime >= goal;
  }

  /// 종료된 세션의 요약. 종료 전에는 null.
  SessionSummary? get summary {
    final start = _startedAt;
    final end = _endedAt;
    if (_state != SessionState.ended || start == null || end == null) {
      return null;
    }
    return SessionSummary.from(
      startedAt: start,
      endedAt: end,
      logs: _logs,
      breaks: _breaks,
    );
  }

  /// 목표 시간을 정한다. 0 이하이면 목표 없음으로 본다.
  void setGoal(Duration? goal) {
    if (isRunning) return;
    _goal = (goal == null || goal <= Duration.zero) ? null : goal;
    notifyListeners();
  }

  /// 공부 시작 전에 "이번에 할 일" 한 줄을 적는다. 공백뿐이면 없는 것으로 본다.
  /// 진행 중에는 바꾸지 못한다.
  void setGoalText(String? text) {
    if (isRunning) return;
    final trimmed = text?.trim();
    _goalText = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    notifyListeners();
  }

  /// 공부 시작 전에 과목을 고른다. 진행 중에는 바꾸지 못한다.
  void setSubject(String? id, String? name) {
    if (isRunning) return;
    _subjectId = id;
    _subjectName = name;
    notifyListeners();
  }

  /// 포모도로를 켜거나 끈다. 진행 중에는 바꾸지 못한다.
  void setPomodoro(PomodoroPlan? plan) {
    if (isRunning) return;
    _pomodoro = plan;
    notifyListeners();
  }

  /// 수동 휴식의 최대 시간. 진행 중에는 바꾸지 못한다.
  void setMaxBreak(Duration? max) {
    if (isRunning) return;
    _maxBreak = (max == null || max <= Duration.zero) ? null : max;
    notifyListeners();
  }

  /// 끝난 세션을 저장용 기록으로 바꾼다. 끝나기 전에는 null.
  StudyRecord? toRecord() {
    final id = _id;
    final start = _startedAt;
    final end = _endedAt;
    if (_state != SessionState.ended ||
        id == null ||
        start == null ||
        end == null) {
      return null;
    }
    return StudyRecord(
      id: id,
      startedAt: start,
      endedAt: end,
      goal: _runGoal,
      logs: List.of(_logs),
      breaks: List.of(_breaks),
      subjectId: _runSubjectId,
      subjectName: _runSubjectName,
      goalText: _runGoalText,
    );
  }

  /// 진행 중인 세션을 앱이 꺼진 뒤에도 되살릴 수 있게 글자로 옮긴다. 진행 중이 아니면 null.
  ///
  /// 경과 시간은 시작 시각에서 계산하므로 따로 저장하지 않는다.
  /// 이탈 중에 앱이 꺼져도 되도록, 아직 돌아오지 않은 이탈의 떠난 시각도 담는다.
  Map<String, dynamic>? toSnapshot() {
    final id = _id;
    final start = _startedAt;
    if (!isRunning || id == null || start == null) return null;
    return {
      'id': id,
      'startedAt': start.toIso8601String(),
      'savedAt': _now().toIso8601String(),
      'goalSeconds': _runGoal?.inSeconds,
      'subjectId': _runSubjectId,
      'subjectName': _runSubjectName,
      'goalText': _runGoalText,
      'pomodoroFocusSeconds': _pomodoro?.focus.inSeconds,
      'pomodoroRestSeconds': _pomodoro?.rest.inSeconds,
      'maxBreakSeconds': _maxBreak?.inSeconds,
      'logs': [for (final log in _logs) log.toJson()],
      'openLeftAt': _openLog?.leftAt.toIso8601String(),
      'breaks': [for (final span in _breaks) span.toJson()],
      'breakStartedAt': _breakStartedAt?.toIso8601String(),
      'breakIsAuto': _breakIsAuto,
      'cycles': _cycles,
      'cycleBaseMillis': _cycleBase.inMilliseconds,
    };
  }

  /// [toSnapshot] 으로 저장한 세션을 되살린다. 이미 진행 중이면 아무것도 하지 않는다.
  ///
  /// - 마지막 저장 뒤 [maxAge] 이내면 진행 중인 세션으로 이어 간다. 앱이 꺼져 있던 시간은
  ///   이탈로 기록하고 사유를 기다린다.
  /// - 그보다 오래됐으면 마지막 저장 시각에 끝난 것으로 보고 끝난 세션으로 만든다.
  ///   돌아오지 못한 이탈은 버린다.
  ///
  /// 읽을 수 없는 내용이면 세션을 건드리지 않고 [RestoreOutcome.none] 을 돌려준다.
  RestoreOutcome restore(
    Map<String, dynamic> json, {
    Duration maxAge = staleSessionAge,
  }) {
    if (isRunning) return RestoreOutcome.none;
    final String id;
    final DateTime start;
    final DateTime savedAt;
    final List<DistractionLog> logs;
    final List<BreakSpan> breaks;
    final DateTime? openLeftAt;
    final DateTime? breakStartedAt;
    final Duration? goal;
    final PomodoroPlan? pomodoro;
    final Duration? maxBreak;
    try {
      id = json['id'] as String;
      start = DateTime.parse(json['startedAt'] as String);
      savedAt = DateTime.parse(json['savedAt'] as String);
      logs = [
        for (final item in (json['logs'] as List? ?? const []))
          DistractionLog.fromJson(item as Map<String, dynamic>),
      ];
      breaks = [
        for (final item in (json['breaks'] as List? ?? const []))
          BreakSpan.fromJson(item as Map<String, dynamic>),
      ];
      final left = json['openLeftAt'] as String?;
      openLeftAt = left == null ? null : DateTime.parse(left);
      final breakStart = json['breakStartedAt'] as String?;
      breakStartedAt = breakStart == null ? null : DateTime.parse(breakStart);
      goal = _secondsOrNull(json['goalSeconds']);
      maxBreak = _secondsOrNull(json['maxBreakSeconds']);
      final focus = _secondsOrNull(json['pomodoroFocusSeconds']);
      final rest = _secondsOrNull(json['pomodoroRestSeconds']);
      pomodoro = (focus == null || rest == null)
          ? null
          : PomodoroPlan(focus: focus, rest: rest);
    } catch (_) {
      return RestoreOutcome.none;
    }

    final now = _now();
    _id = id;
    _startedAt = start;
    _endedAt = null;
    _goal = goal;
    _runGoal = goal;
    _runSubjectId = json['subjectId'] as String?;
    _runSubjectName = json['subjectName'] as String?;
    _subjectId = _runSubjectId;
    _subjectName = _runSubjectName;
    _runGoalText = json['goalText'] as String?;
    _goalText = _runGoalText;
    _pomodoro = pomodoro;
    _maxBreak = maxBreak;
    _logs
      ..clear()
      ..addAll(logs);
    _breaks
      ..clear()
      ..addAll(breaks);
    _breakStartedAt = breakStartedAt;
    _breakIsAuto = json['breakIsAuto'] as bool? ?? false;
    _cycles = (json['cycles'] as num?)?.toInt() ?? 0;
    _cycleBase = Duration(
      milliseconds: (json['cycleBaseMillis'] as num?)?.toInt() ?? 0,
    );
    _inactiveAt = null;
    _openLog = null;
    _openFromUnlock = false;
    _missionHold = false;
    _locked = false;
    _awaitingReason = null;

    if (now.difference(savedAt) > maxAge) {
      _closeBreak(savedAt);
      _state = SessionState.ended;
      _endedAt = savedAt.isBefore(start) ? start : savedAt;
      notifyListeners();
      return RestoreOutcome.autoEnded;
    }

    _state = SessionState.running;
    // 앱이 꺼져 있던 동안은 이탈이었다. 지금 돌아왔으니 이탈을 닫고 사유를 묻는다.
    if (openLeftAt != null && !isOnBreak) {
      final log = DistractionLog(leftAt: openLeftAt)..returnedAt = now;
      _logs.add(log);
      _awaitingReason = log;
    }
    notifyListeners();
    return RestoreOutcome.resumed;
  }

  static Duration? _secondsOrNull(Object? seconds) =>
      seconds == null ? null : Duration(seconds: (seconds as num).toInt());

  /// 시간이 흐르며 세션이 스스로 해야 할 일을 한다. 화면의 갱신 타이머가 부른다.
  ///
  /// - 포모도로: 집중 시간을 채우면 휴식을, 휴식 시간을 채우면 집중을 시작한다.
  /// - 수동 휴식이 최대 시간을 넘으면 휴식을 끝낸다.
  ///
  /// 앱이 화면 밖에 있던 동안에는 불리지 않으므로, 돌아왔을 때 한꺼번에 처리한다.
  SessionTick tick() {
    if (!isRunning) return SessionTick.none;
    if (isOnBreak) {
      final plan = _pomodoro;
      if (_breakIsAuto && plan != null) {
        if (currentBreak >= plan.rest) {
          endBreak();
          return SessionTick.pomodoroBreakEnded;
        }
      } else {
        final max = _maxBreak;
        if (max != null && currentBreak >= max) {
          endBreak();
          return SessionTick.breakLimitReached;
        }
      }
      return SessionTick.none;
    }
    final plan = _pomodoro;
    if (plan != null && cycleFocus >= plan.focus) {
      _startBreak(auto: true);
      return SessionTick.pomodoroBreakStarted;
    }
    return SessionTick.none;
  }

  /// 사유 선택을 기다리는 가장 최근 이탈 기록.
  DistractionLog? get awaitingReason => _awaitingReason;

  Duration get elapsed {
    final start = _startedAt;
    if (start == null) return Duration.zero;
    final elapsed = (_endedAt ?? _now()).difference(start);
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  int _countOf(ReasonCategory category) =>
      _logs.where((log) => log.reason.category == category).length;

  int get confirmedCount => _countOf(ReasonCategory.confirmed);
  int get excludedCount => _countOf(ReasonCategory.excluded);
  int get undecidedCount => _countOf(ReasonCategory.undecided);

  Duration get totalAway => _logs.fold(
    Duration.zero,
    (sum, log) => sum + (log.duration ?? Duration.zero),
  );

  /// 세션을 시작한다. 이미 진행 중이면 아무것도 하지 않고 false 를 돌려준다.
  bool start() {
    if (isRunning) return false;
    _state = SessionState.running;
    _startedAt = _now();
    _id = _startedAt!.microsecondsSinceEpoch.toString();
    _runGoal = _goal;
    _runSubjectId = _subjectId;
    _runSubjectName = _subjectName;
    _runGoalText = _goalText;
    _endedAt = null;
    _inactiveAt = null;
    _openLog = null;
    _openFromUnlock = false;
    _missionHold = false;
    _locked = false;
    _awaitingReason = null;
    _logs.clear();
    _breaks.clear();
    _breakStartedAt = null;
    _breakIsAuto = false;
    _cycles = 0;
    _cycleBase = Duration.zero;
    notifyListeners();
    return true;
  }

  void end() {
    if (!isRunning) return;
    final now = _now();
    _closeBreak(now);
    _state = SessionState.ended;
    _endedAt = now;
    _inactiveAt = null;
    _openLog = null;
    _missionHold = false;
    _awaitingReason = null;
    notifyListeners();
  }

  /// 휴식을 시작한다. 진행 중이 아니거나 이미 휴식 중이면 false.
  ///
  /// 휴식 중에는 앱을 떠나도 이탈로 기록하지 않는다.
  bool startBreak() => _startBreak(auto: false);

  bool _startBreak({required bool auto}) {
    if (!isRunning || isOnBreak) return false;
    _breakStartedAt = _now();
    _breakIsAuto = auto;
    if (auto) _cycles++;
    _inactiveAt = null;
    notifyListeners();
    return true;
  }

  void endBreak() {
    if (!isOnBreak) return;
    _closeBreak(_now());
    notifyListeners();
  }

  void _closeBreak(DateTime now) {
    final start = _breakStartedAt;
    if (start == null) return;
    _breaks.add(
      BreakSpan(startedAt: start, endedAt: now.isBefore(start) ? start : now),
    );
    _breakStartedAt = null;
    // 자동 휴식이 끝나면 새 집중 바퀴가 지금부터 시작된다.
    if (_breakIsAuto) {
      _breakIsAuto = false;
      _cycleBase = focusTime;
    }
  }

  /// 앱 생명주기 변화를 받아 이탈 후보를 기록한다.
  ///
  /// inactive 만으로는(알림창을 내리는 경우 등) 이탈로 보지 않고,
  /// hidden/paused 까지 이어진 경우에만 inactive 시각부터 이탈로 기록한다.
  ///
  /// 화면이 꺼져 있거나 잠겨 있는 동안([onScreen])에는 앱이 화면 밖으로 가도 이탈로 보지 않는다.
  void onLifecycle(AppLifecycleState state) {
    _lifecycle = state;
    if (!isRunning || isOnBreak) return;
    final now = _now();
    switch (state) {
      case AppLifecycleState.inactive:
        if (_openLog == null && !_locked) _inactiveAt ??= now;
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (!_locked) _openLog ??= DistractionLog(leftAt: _inactiveAt ?? now);
        _inactiveAt = null;
      case AppLifecycleState.resumed:
        // 앱이 앞에 와 있으니 화면은 켜져 있고 잠금도 풀린 것이다.
        _locked = false;
        _inactiveAt = null;
        final log = _openLog;
        if (log == null) return;
        // 복귀 미션을 기다리는 중이면 이탈을 닫지 않는다. 앱이 스스로 앞으로 온 것이어서
        // 사용자가 돌아온 것이 아니기 때문이다. 미션을 마치거나 건너뛸 때 닫는다.
        if (_missionHold) {
          notifyListeners();
          return;
        }
        // 잠금을 푼 직후 바로 앱으로 돌아온 것은 이탈이 아니다(신호 순서가 뒤바뀐 경우).
        if (_openFromUnlock && now.difference(log.leftAt) < unlockGrace) {
          _openLog = null;
          _openFromUnlock = false;
          return;
        }
        _openFromUnlock = false;
        log.returnedAt = now;
        _logs.add(log);
        _openLog = null;
        _awaitingReason = log;
        notifyListeners();
      case AppLifecycleState.detached:
        break;
    }
  }

  /// 복귀 미션을 시작한다. 지금 앱을 떠나 있을 때만 의미가 있고, 아니면 false 를 돌려준다.
  ///
  /// 이 뒤로는 앱이 앞으로 돌아와도 이탈이 닫히지 않고 [missionPending] 이 true 가 된다.
  /// 사용자가 미션을 마치거나 건너뛰면 [finishMission] 으로 닫는다.
  bool beginMission() {
    final log = _openLog;
    if (!isRunning || isOnBreak || log == null || _missionHold) {
      return false;
    }
    _missionHold = true;
    // 미션이 시작됐다는 표시. 마치기 전에 화면이 꺼져 닫혀도 "건너뜀" 쪽으로 센다.
    log.missionShown = true;
    notifyListeners();
    return true;
  }

  /// 복귀 미션을 끝낸다. 이탈을 지금 닫고(= 사용자가 돌아온 순간) 사유를 묻는 단계로 넘긴다.
  ///
  /// [done] 이 true 면 미션을 마친 것이고 false 면 건너뛴 것이다. 건너뛰어도 이탈은 닫힌다.
  void finishMission({required bool done}) {
    final log = _openLog;
    if (!_missionHold || log == null) return;
    log.returnedAt = _now();
    log.missionDone = done;
    _logs.add(log);
    _openLog = null;
    _openFromUnlock = false;
    _missionHold = false;
    _awaitingReason = log;
    notifyListeners();
  }

  /// 화면이 꺼지고 켜지고 잠금이 풀리는 신호를 받아, 화면 꺼짐을 이탈에서 뺀다.
  ///
  /// - 앱을 보다가 화면이 꺼지면 앱이 `paused` 로 가도 이탈이 아니다.
  /// - 홈 버튼으로 나가 있다가 화면이 꺼지면, 나간 시각부터 **꺼진 시각까지만** 이탈이다.
  ///   꺼져 있던 시간은 넣지 않는다.
  /// - 잠금을 풀었는데도 앱으로 돌아오지 않았다면, 그 시각부터 다시 이탈이 시작된다.
  ///
  /// 화면 꺼짐과 앱 생명주기는 거의 동시에 오지만 순서가 뒤바뀔 수 있다.
  void onScreen(ScreenEvent event) {
    final now = _now();
    switch (event) {
      case ScreenEvent.off:
        _locked = true;
        // 화면이 꺼지면 미션을 기다릴 수 없다. 아래에서 이탈을 꺼진 시각에 닫는다.
        _missionHold = false;
        if (!isRunning || isOnBreak) return;
        _inactiveAt = null;
        final log = _openLog;
        if (log == null) return;
        _openLog = null;
        _openFromUnlock = false;
        // 화면이 꺼지면서 앱이 화면 밖으로 간 것이다. 생명주기 신호가 먼저 와 버린 경우.
        if (now.difference(log.leftAt) <= screenOffGrace) return;
        // 이미 나가 있던 중에 꺼졌다. 꺼진 시각에 이탈을 끝낸다.
        log.returnedAt = now;
        _logs.add(log);
        _awaitingReason = log;
        notifyListeners();
      case ScreenEvent.on:
        break;
      case ScreenEvent.present:
        _locked = false;
        if (!isRunning || isOnBreak || _openLog != null) return;
        final away =
            _lifecycle == AppLifecycleState.hidden ||
            _lifecycle == AppLifecycleState.paused;
        if (!away) return;
        _openLog = DistractionLog(leftAt: now);
        _openFromUnlock = true;
    }
  }

  /// 사유를 지정한다. [log] 를 주면 그 기록에 적용하고(시트가 열린 사이
  /// 대기 중인 기록이 바뀌거나 세션이 끝났어도 안전), 생략하면 대기 중인 기록에 적용한다.
  void setReason(DistractionReason reason, {DistractionLog? log}) {
    final target = log ?? _awaitingReason;
    if (target == null || !_logs.contains(target)) return;
    target.reason = reason;
    if (identical(_awaitingReason, target)) _awaitingReason = null;
    notifyListeners();
  }

  /// 이미 저장된 이탈 기록의 사유를 바꾼다. 세션이 끝난 뒤에도 가능하다.
  void changeReason(DistractionLog log, DistractionReason reason) {
    if (!_logs.contains(log)) return;
    log.reason = reason;
    notifyListeners();
  }

  void removeLog(DistractionLog log) {
    if (!_logs.remove(log)) return;
    if (identical(_awaitingReason, log)) _awaitingReason = null;
    notifyListeners();
  }

  /// 사유를 고르지 않고 넘어간다. 이탈 기록은 "미선택"으로 남는다.
  void skipReason({DistractionLog? log}) {
    if (_awaitingReason == null) return;
    if (log != null && !identical(_awaitingReason, log)) return;
    _awaitingReason = null;
    notifyListeners();
  }
}
