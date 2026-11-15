import 'dart:async';

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/study_store.dart';
import '../models/distraction_log.dart';
import '../models/nudge_level.dart';
import '../models/subject.dart';
import '../nudge/nudge_scheduler.dart';
import '../platform/screen_events.dart';
import '../session/focus_session.dart';
import '../session/pomodoro.dart';
import 'app_theme.dart';
import 'goal_picker.dart';
import 'log_tile.dart';
import 'memo_sheet.dart';
import 'mission_page.dart';
import 'reason_sheet.dart';
import 'session_summary_dialog.dart';
import 'settings_page.dart';
import 'subject_picker.dart';

class FocusTimerPage extends StatefulWidget {
  const FocusTimerPage({
    super.key,
    this.session,
    this.store,
    this.screenEvents,
    this.nudge,
  });

  /// 이탈이 길어질 때 질문 알림을 보내는 규칙. 없으면 알림을 보내지 않는다(테스트용).
  /// 앱에서는 `main.dart`가 넣어 준다.
  final NudgeScheduler? nudge;

  /// 테스트에서 가짜 시계를 쓰는 세션을 넣기 위한 주입 지점.
  final FocusSession? session;

  /// 화면 꺼짐·켜짐·잠금 해제 신호. 없으면 화면 꺼짐을 구분하지 않는다(테스트용).
  /// 앱에서는 `main.dart`가 안드로이드의 신호를 넣어 준다.
  final Stream<ScreenEvent>? screenEvents;

  /// 기록·과목·메모·설정을 저장하는 곳. 없으면 타이머만 쓴다(저장·과목·메모·설정 없음).
  final StudyStore? store;

  @override
  State<FocusTimerPage> createState() => _FocusTimerPageState();
}

class _FocusTimerPageState extends State<FocusTimerPage>
    with WidgetsBindingObserver {
  late final FocusSession _session = widget.session ?? FocusSession();
  Timer? _refresh;
  StreamSubscription<ScreenEvent>? _screenSub;
  final TextEditingController _goalText = TextEditingController();
  bool _sheetOpen = false;
  bool _missionOpen = false;
  bool _goalAnnounced = false;
  int? _appliedDefaultGoal;

  StudyStore? get _store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _applySettings(firstTime: true);
    _restoreActive();
    _goalText.text = _session.goalText ?? '';
    _session.addListener(_onSessionChanged);
    _store?.addListener(_onStoreChanged);
    _screenSub = widget.screenEvents?.listen(_onScreenEvent);
    // 알림 규칙이 3분에 미션을 시작할 때 세션이 미션을 기다리는 상태가 되게 한다.
    widget.nudge?.onMission = _session.beginMission;
    // 앱을 열자마자 이어진 세션이 있으면 공부 중 알림도 다시 띄운다.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncNudge());
  }

  /// 세션과 설정에 맞춰 공부 중 알림과 질문 알림을 맞춘다.
  void _syncNudge() {
    widget.nudge?.sync(
      session: _session,
      level: _store?.settings.nudgeLevel ?? NudgeLevel.off,
    );
  }

  /// 세션이 바뀐 뒤 해야 할 일: 진행 중 세션 저장, 알림 맞추기.
  void _afterSessionChange() {
    _saveActive();
    _syncNudge();
  }

  /// 화면이 꺼지고 켜지는 신호를 세션에 알린다. 화면 꺼짐은 이탈이 아니다.
  void _onScreenEvent(ScreenEvent event) {
    _session.onScreen(event);
    // 이탈 후보를 버리기만 한 경우에는 세션이 알림을 보내지 않으므로 직접 저장한다.
    _afterSessionChange();
  }

  /// 앱이 꺼진 채 남은 진행 중 세션이 있으면 이어 가거나, 너무 오래됐으면 끝낸다.
  void _restoreActive() {
    final store = _store;
    final snapshot = store?.activeSession;
    if (store == null || snapshot == null) return;
    switch (_session.restore(snapshot)) {
      case RestoreOutcome.resumed:
        _goalAnnounced = _session.goalReached;
        _startRefresh();
        // 화면이 그려진 뒤에 안내하고, 꺼져 있던 시간의 이탈 사유를 묻는다.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _toast('꺼져 있던 앱을 다시 열어 진행 중이던 세션을 이어서 보여 드려요.');
          if (_session.awaitingReason != null && !_sheetOpen) _askReason();
        });
      case RestoreOutcome.autoEnded:
        final record = _session.toRecord();
        if (record != null) store.upsertRecord(record);
        store.clearActiveSession();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _toast('오래 전에 꺼진 세션이라 마지막으로 저장된 시각에 끝냈어요. 기록 탭에서 볼 수 있어요.');
        });
      case RestoreOutcome.none:
        store.clearActiveSession();
    }
  }

  /// 진행 중인 세션을 기기에 저장한다. 끝났거나 시작 전이면 저장된 것을 지운다.
  void _saveActive() {
    final store = _store;
    if (store == null) return;
    final snapshot = _session.toSnapshot();
    if (snapshot != null) {
      store.saveActiveSession(snapshot);
    } else {
      store.clearActiveSession();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _screenSub?.cancel();
    _goalText.dispose();
    widget.nudge?.onMission = null;
    widget.nudge?.dispose();
    _session.removeListener(_onSessionChanged);
    _store?.removeListener(_onStoreChanged);
    _refresh?.cancel();
    if (widget.session == null) _session.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _session.onLifecycle(state);
    // 화면 밖으로 나가는 순간(paused)에는 세션이 알림을 보내지 않으므로 직접 저장한다.
    // 앱이 꺼지기 직전이 바로 이때라서, 떠난 시각을 여기서 남겨 둔다.
    // 질문 알림도 이때 예약한다.
    _afterSessionChange();
    if (state == AppLifecycleState.resumed && mounted) {
      // 화면 밖에 있던 동안 지나간 포모도로·휴식 시간을 돌아오자마자 처리한다.
      _handleTick();
      // 복귀 즉시 실제 경과 시간으로 다시 그린다.
      setState(() {});
    }
  }

  void _onSessionChanged() {
    if (!mounted) return;
    _afterSessionChange();
    setState(() {});
    if (_session.missionPending && !_missionOpen && !_sheetOpen) _openMission();
    if (_session.awaitingReason != null && !_sheetOpen) _askReason();
  }

  /// 복귀 미션 화면을 띄운다. 이번에 할 일을 따라 쓰거나 건너뛰면 이탈이 그 순간에 끝난다.
  ///
  /// 앱이 아직 화면 밖에 있어도 미리 띄워 두면, 앱이 앞으로 왔을 때(스스로 오든 사용자가
  /// 돌아오든) 바로 이 화면이 보인다.
  Future<void> _openMission() async {
    final goal = _session.goalText;
    if (goal == null) return;
    _missionOpen = true;
    try {
      final result = await Navigator.of(context).push<MissionResult>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => MissionPage(goalText: goal),
        ),
      );
      // 이탈을 닫으면 사유를 묻는 시트가 이어서 뜬다.
      _session.finishMission(done: result == MissionResult.done);
    } finally {
      _missionOpen = false;
    }
  }

  void _onStoreChanged() {
    if (!mounted) return;
    _applySettings();
    _syncNudge();
    setState(() {});
  }

  /// 설정 화면에서 정한 값을 세션에 옮긴다. 진행 중에는 세션이 알아서 무시한다.
  ///
  /// 값이 그대로면 아무것도 하지 않는다(세션 알림이 저장소 알림을 부르는 고리를 막는다).
  void _applySettings({bool firstTime = false}) {
    final store = _store;
    if (store == null || _session.isRunning) return;
    final settings = store.settings;

    final plan = settings.pomodoroEnabled
        ? PomodoroPlan(
            focus: Duration(minutes: settings.pomodoroFocusMinutes),
            rest: Duration(minutes: settings.pomodoroRestMinutes),
          )
        : null;
    final current = _session.pomodoro;
    if (current?.focus != plan?.focus || current?.rest != plan?.rest) {
      _session.setPomodoro(plan);
    }

    final maxBreak = settings.maxBreakMinutes == null
        ? null
        : Duration(minutes: settings.maxBreakMinutes!);
    if (_session.maxBreak != maxBreak) _session.setMaxBreak(maxBreak);

    final defaultGoal = settings.defaultGoalMinutes;
    if (firstTime) {
      if (_session.goal == null && defaultGoal != null) {
        _session.setGoal(Duration(minutes: defaultGoal));
      }
      final last = store.subjectById(settings.lastSubjectId);
      if (last != null && _session.subjectId == null) {
        _session.setSubject(last.id, last.name);
      }
    } else if (defaultGoal != _appliedDefaultGoal) {
      _session.setGoal(
        defaultGoal == null ? null : Duration(minutes: defaultGoal),
      );
    }
    _appliedDefaultGoal = defaultGoal;

    // 고른 과목이 설정 화면에서 지워졌거나 이름이 바뀌었으면 맞춘다.
    final subjectId = _session.subjectId;
    if (subjectId != null) {
      final subject = store.subjectById(subjectId);
      if (subject == null) {
        _session.setSubject(null, null);
      } else if (subject.name != _session.subjectName) {
        _session.setSubject(subject.id, subject.name);
      }
    }
  }

  /// 화면 갱신용일 뿐이며 시간을 세지 않는다. 시간은 항상 시작 시각과의 차이로 계산한다.
  void _startRefresh() {
    _refresh?.cancel();
    _refresh = Timer.periodic(const Duration(milliseconds: 250), (_) {
      _handleTick();
      setState(() {});
      _announceGoal();
    });
  }

  /// 세션이 시간 때문에 스스로 한 일(포모도로 전환 등)을 짧게 알린다.
  void _handleTick() {
    final plan = _session.pomodoro;
    switch (_session.tick()) {
      case SessionTick.pomodoroBreakStarted:
        _toast(
          plan == null
              ? '집중 시간을 채웠어요. 쉬어 가요.'
              : '집중 ${plan.focus.inMinutes}분 끝! ${plan.rest.inMinutes}분 쉬어요.',
        );
      case SessionTick.pomodoroBreakEnded:
        _toast('휴식이 끝났어요. 다시 집중해 볼까요?');
      case SessionTick.breakLimitReached:
        _toast('휴식 시간이 다 돼서 자동으로 끝냈어요.');
      case SessionTick.none:
        break;
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// 목표 시간을 채우는 순간 한 번만 알린다. 세션은 계속 진행된다.
  void _announceGoal() {
    if (_goalAnnounced || !_session.goalReached) return;
    _goalAnnounced = true;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('목표 시간을 채웠어요. 더 이어가도 좋아요.')));
  }

  void _start() {
    FocusScope.of(context).unfocus();
    _goalAnnounced = false;
    if (!_session.start()) return;
    _startRefresh();
    final subjectId = _session.subjectId;
    final store = _store;
    if (store != null && store.settings.lastSubjectId != subjectId) {
      store.updateSettings(
        subjectId == null
            ? store.settings.copyWith(clearLastSubject: true)
            : store.settings.copyWith(lastSubjectId: subjectId),
      );
    }
  }

  void _end() {
    _refresh?.cancel();
    _session.end();
    // 끝나는 순간 기록으로 저장한다. 앱을 닫아도 남는다.
    final record = _session.toRecord();
    if (record != null) _store?.upsertRecord(record);
  }

  /// 끝난 세션에서 이탈 기록을 고치거나 지우면, 이미 저장된 기록에도 반영한다.
  /// 기록 탭에서 지운 세션이 되살아나지 않도록, 저장소에 남아 있을 때만 고친다.
  void _syncSavedLogs() {
    final record = _session.toRecord();
    if (record != null) _store?.updateRecordLogs(record.id, record.logs);
  }

  Future<void> _showSummary() async {
    final summary = _session.summary;
    if (summary == null) return;
    await showSessionSummary(
      context,
      summary: summary,
      focusTime: _session.focusTime,
      breakTotal: _session.breakTotal,
      goal: _session.goal,
    );
  }

  Future<bool> _confirm({
    required String title,
    required String content,
    required String actionLabel,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _confirmEnd() async {
    final confirmed = await _confirm(
      title: '세션을 종료할까요?',
      content: '종료하면 경과 시간이 멈춥니다.',
      actionLabel: '종료',
    );
    if (!confirmed) return;
    _end();
    if (mounted) await _showSummary();
  }

  Future<void> _confirmDelete(DistractionLog log) async {
    final confirmed = await _confirm(
      title: '이탈 기록을 삭제할까요?',
      content: '삭제한 기록은 되돌릴 수 없습니다.',
      actionLabel: '삭제',
    );
    if (!confirmed) return;
    _session.removeLog(log);
    _syncSavedLogs();
  }

  /// 복귀 직후 방금 이탈의 사유를 묻는다. 고르지 않으면 "미선택"으로 남는다.
  Future<void> _askReason() async {
    final log = _session.awaitingReason;
    if (log == null) return;
    _sheetOpen = true;
    final picked = await showReasonSheet(
      context,
      title: '방금 이탈은 어떤 이유였나요?',
      hint: "고르지 않고 닫으면 '미선택'으로 남아요.",
    );
    // 아래 처리가 끝날 때까지 _sheetOpen 을 유지한다. 사유를 저장하면 리스너가
    // 불리는데, 그 자리에서 "대기 중인 새 이탈"용 시트가 또 뜨는 것을 막기 위해서다.
    try {
      if (picked != null) {
        _session.setReason(picked, log: log);
      } else {
        _session.skipReason(log: log);
      }
      // 시트가 열린 사이 새 이탈이 생겼다면 다시 묻지 않고 "미선택"으로 남긴다.
      // 사유는 기록 탭에서 나중에 바꿀 수 있다.
      if (_session.awaitingReason != null) _session.skipReason();
    } finally {
      _sheetOpen = false;
    }
    // 시트가 열린 사이 미션이 시작됐다면 이제 띄운다.
    if (mounted && _session.missionPending && !_missionOpen) _openMission();
  }

  Future<void> _editReason(DistractionLog log) async {
    final picked = await showReasonSheet(context, title: '이탈 사유 변경');
    if (picked == null) return;
    _session.changeReason(log, picked);
    _syncSavedLogs();
  }

  Future<void> _writeMemo() async {
    final store = _store;
    if (store == null) return;
    final text = await showMemoSheet(
      context,
      subjectName: _session.subjectName,
    );
    if (text == null) return;
    store.addMemo(
      text,
      sessionId: _session.id,
      subjectName: _session.subjectName,
    );
    _toast('질문을 적어 뒀어요. 기록 탭에서 다시 볼 수 있어요.');
  }

  void _addSubject(String name) {
    final subject = _store?.addSubject(name);
    if (subject != null) _session.setSubject(subject.id, subject.name);
  }

  @override
  Widget build(BuildContext context) {
    final running = _session.isRunning;
    final colors = AppColors.of(context);
    final store = _store;
    final onBreak = _session.isOnBreak;
    final plan = _session.pomodoro;
    final pomodoroRunning = running && plan != null;
    final tone = !running
        ? (fg: colors.neutral, bg: colors.neutralSoft)
        : onBreak
        ? (fg: colors.rest, bg: colors.restSoft)
        : (fg: colors.focus, bg: colors.focusSoft);
    const tall = Size(0, 52);

    // 포모도로 중에는 지금 단계의 남은 시간을 크게 보여 주고, 총 집중 시간은 따로 둔다.
    final String clock;
    final double? ringProgress;
    if (pomodoroRunning) {
      final left = _session.isAutoBreak
          ? plan.rest - _session.currentBreak
          : plan.focus - _session.cycleFocus;
      clock = formatClock(left.isNegative ? Duration.zero : left);
      ringProgress = _session.cycleProgress;
    } else {
      clock = formatClock(_session.focusTime);
      ringProgress = _session.progress;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('집중 타이머'),
        actions: [if (store != null) SettingsButton(store: store)],
      ),
      body: SafeArea(
        top: false,
        // 웹·태블릿처럼 넓은 화면에서도 폰 너비 정도로 가운데에 모은다.
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            // 작은 폰에서도 넘치지 않도록 화면 전체를 스크롤 가능하게 둔다.
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                    child: Column(
                      children: [
                        _TimerRing(
                          clock: clock,
                          progress: ringProgress,
                          color: tone.fg,
                          track: running ? tone.bg : colors.neutralSoft,
                        ),
                        const SizedBox(height: 14),
                        _StatePill(
                          label: _stateLabel(),
                          color: tone.fg,
                          background: tone.bg,
                        ),
                        if (pomodoroRunning) ...[
                          const SizedBox(height: 8),
                          Text(
                            '총 집중 ${formatClock(_session.focusTime)}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        GoalPicker(
                          goal: _session.goal,
                          enabled: !running,
                          onChanged: _session.setGoal,
                        ),
                        if (store != null) ...[
                          const SizedBox(height: 14),
                          SubjectPicker(
                            subjects: store.subjects,
                            selectedId: _session.subjectId,
                            enabled: !running,
                            onSelected: (Subject? subject) =>
                                _session.setSubject(subject?.id, subject?.name),
                            onAdd: _addSubject,
                          ),
                        ],
                        // 시작 전에는 적을 수 있고, 진행 중에는 적어 둔 것만 보여 준다.
                        if (!running ||
                            (_session.goalText ?? '').isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _GoalTextField(
                            controller: _goalText,
                            enabled: !running,
                            onChanged: _session.setGoalText,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: FilledButton(
                        style: FilledButton.styleFrom(minimumSize: tall),
                        onPressed: running ? null : _start,
                        child: const Text('공부 시작'),
                      ),
                    ),
                    if (running) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 5,
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: tall,
                            backgroundColor: colors.restSoft,
                            foregroundColor: colors.rest,
                          ),
                          onPressed: onBreak
                              ? _session.endBreak
                              : _session.startBreak,
                          child: Text(onBreak ? '휴식 끝' : '휴식 시작'),
                        ),
                      ),
                    ],
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(minimumSize: tall),
                        onPressed: running ? _confirmEnd : null,
                        child: const Text('종료'),
                      ),
                    ),
                  ],
                ),
                if (running && store != null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: tall),
                    onPressed: _writeMemo,
                    icon: const Icon(Icons.edit_note),
                    label: const Text('막힌 질문 메모'),
                  ),
                ],
                if (_session.state == SessionState.ended) ...[
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: tall),
                    onPressed: _showSummary,
                    icon: const Icon(Icons.insights_outlined),
                    label: const Text('세션 요약 보기'),
                  ),
                ],
                const SizedBox(height: 14),
                _Summary(session: _session),
                const SizedBox(height: 22),
                if (_session.logs.isEmpty)
                  const _EmptyLogs()
                else ...[
                  _LogHeader(count: _session.logs.length),
                  const SizedBox(height: 10),
                  for (final log in _session.logs)
                    DistractionLogTile(
                      log: log,
                      onEdit: () => _editReason(log),
                      onDelete: () => _confirmDelete(log),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _stateLabel() {
    final goal = _session.goal;
    final plan = _session.pomodoro;
    return switch (_session.state) {
      SessionState.idle => '시작 전',
      SessionState.running when _session.isAutoBreak && plan != null =>
        '쉬는 시간 · ${plan.rest.inMinutes}분 중 '
            '${formatAway(_session.currentBreak)}',
      SessionState.running when _session.isOnBreak =>
        '휴식 중 · ${formatAway(_session.currentBreak)}',
      SessionState.running when plan != null =>
        '집중 ${_session.cycleNumber}번째 · ${plan.focus.inMinutes}분',
      SessionState.running when goal == null => '집중 중',
      SessionState.running when _session.goalReached => '목표 달성 · 계속 집중 중',
      SessionState.running =>
        '집중 중 · 목표 ${goal!.inMinutes}분의 '
            '${(_session.progress! * 100).floor()}%',
      SessionState.ended => '종료됨',
    };
  }
}

/// 공부를 시작하기 전에 "이번에 할 일"을 한 줄 적는 칸. 비워 두고 시작해도 된다.
class _GoalTextField extends StatelessWidget {
  const _GoalTextField({
    required this.controller,
    required this.enabled,
    required this.onChanged,
  });

  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      maxLength: 60,
      maxLines: 1,
      textInputAction: TextInputAction.done,
      onChanged: onChanged,
      decoration: const InputDecoration(
        labelText: '이번에 할 일 (비워도 돼요)',
        hintText: '예: 수학 3단원 문제 풀기',
        prefixIcon: Icon(Icons.flag_outlined),
        counterText: '',
      ),
    );
  }
}

/// 경과 시간을 가운데에 두고, 목표가 있으면 둘레에 진행률을 그린다.
/// 목표가 없으면 비어 있는 고리만 보여 준다.
class _TimerRing extends StatelessWidget {
  const _TimerRing({
    required this.clock,
    required this.progress,
    required this.color,
    required this.track,
  });

  final String clock;
  final double? progress;
  final Color color;
  final Color track;

  static const _stroke = 12.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox.square(
      dimension: 208,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (progress != null)
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: _stroke,
                strokeCap: StrokeCap.round,
                color: color,
                backgroundColor: track,
              ),
            )
          else
            SizedBox.expand(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: track, width: _stroke),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(32),
            child: FittedBox(
              child: Text(
                clock,
                style: theme.textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 지금 상태를 색 점과 함께 알려 주는 알약 모양 표시.
class _StatePill extends StatelessWidget {
  const _StatePill({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.session});

  final FocusSession session;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final stats = [
      _Stat(
        label: '확정 이탈',
        value: '${session.confirmedCount}회',
        color: colors.away,
      ),
      _Stat(
        label: '제외',
        value: '${session.excludedCount}회',
        color: colors.neutral,
      ),
      _Stat(
        label: '미확정',
        value: '${session.undecidedCount}회',
        color: colors.rest,
      ),
      _Stat(
        label: '총 이탈',
        value: formatAway(session.totalAway),
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        // IntrinsicHeight 는 글꼴이 다른 환경(웹)에서 높이가 어긋나 오류가 나서 쓰지 않는다.
        // 칸 구분선은 칸의 왼쪽 테두리로 그린다.
        child: Row(
          children: [
            for (var i = 0; i < stats.length; i++)
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: i == 0
                        ? null
                        : Border(left: BorderSide(color: colors.border)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: stats[i],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 긴 시간("14분 0초")도 칸을 넘지 않도록 글자를 줄인다.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _LogHeader extends StatelessWidget {
  const _LogHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          '이탈 기록',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const Spacer(),
        Text(
          '$count건',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _EmptyLogs extends StatelessWidget {
  const _EmptyLogs();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Icon(Icons.inbox_outlined, size: 36, color: muted),
          const SizedBox(height: 10),
          const Text(
            '아직 이탈 기록이 없습니다',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '공부 중 앱을 떠났다 돌아오면 여기에 쌓여요',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}
