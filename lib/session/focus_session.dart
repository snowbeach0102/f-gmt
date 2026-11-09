import 'package:flutter/widgets.dart';

import '../models/break_span.dart';
import '../models/distraction_log.dart';
import '../models/distraction_reason.dart';
import 'session_summary.dart';

typedef Now = DateTime Function();

enum SessionState { idle, running, ended }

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
  DistractionLog? _awaitingReason;
  final List<DistractionLog> _logs = [];

  /// 목표 집중 시간. null 이면 목표 없이 잰다. 진행 중에는 바꾸지 못한다.
  Duration? _goal;

  /// 끝난 휴식들과, 지금 진행 중인 휴식의 시작 시각.
  final List<BreakSpan> _breaks = [];
  DateTime? _breakStartedAt;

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
    _endedAt = null;
    _inactiveAt = null;
    _openLog = null;
    _awaitingReason = null;
    _logs.clear();
    _breaks.clear();
    _breakStartedAt = null;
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
    _awaitingReason = null;
    notifyListeners();
  }

  /// 휴식을 시작한다. 진행 중이 아니거나 이미 휴식 중이면 false.
  ///
  /// 휴식 중에는 앱을 떠나도 이탈로 기록하지 않는다.
  bool startBreak() {
    if (!isRunning || isOnBreak) return false;
    _breakStartedAt = _now();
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
  }

  /// 앱 생명주기 변화를 받아 이탈 후보를 기록한다.
  ///
  /// inactive 만으로는(알림창을 내리는 경우 등) 이탈로 보지 않고,
  /// hidden/paused 까지 이어진 경우에만 inactive 시각부터 이탈로 기록한다.
  void onLifecycle(AppLifecycleState state) {
    if (!isRunning || isOnBreak) return;
    final now = _now();
    switch (state) {
      case AppLifecycleState.inactive:
        if (_openLog == null) _inactiveAt ??= now;
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _openLog ??= DistractionLog(leftAt: _inactiveAt ?? now);
        _inactiveAt = null;
      case AppLifecycleState.resumed:
        _inactiveAt = null;
        final log = _openLog;
        if (log == null) return;
        log.returnedAt = now;
        _logs.add(log);
        _openLog = null;
        _awaitingReason = log;
        notifyListeners();
      case AppLifecycleState.detached:
        break;
    }
  }

  void setReason(DistractionReason reason) {
    final log = _awaitingReason;
    if (log == null) return;
    log.reason = reason;
    _awaitingReason = null;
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
  void skipReason() {
    if (_awaitingReason == null) return;
    _awaitingReason = null;
    notifyListeners();
  }
}
