import 'dart:async';

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../models/distraction_log.dart';
import '../models/distraction_reason.dart';
import '../session/focus_session.dart';
import 'goal_picker.dart';
import 'session_summary_dialog.dart';

class FocusTimerPage extends StatefulWidget {
  const FocusTimerPage({super.key, this.session});

  /// 테스트에서 가짜 시계를 쓰는 세션을 넣기 위한 주입 지점.
  final FocusSession? session;

  @override
  State<FocusTimerPage> createState() => _FocusTimerPageState();
}

class _FocusTimerPageState extends State<FocusTimerPage>
    with WidgetsBindingObserver {
  late final FocusSession _session = widget.session ?? FocusSession();
  Timer? _refresh;
  bool _sheetOpen = false;
  bool _goalAnnounced = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_onSessionChanged);
    _refresh?.cancel();
    if (widget.session == null) _session.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _session.onLifecycle(state);
    // 복귀 즉시 실제 경과 시간으로 다시 그린다.
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  void _onSessionChanged() {
    if (!mounted) return;
    setState(() {});
    if (_session.awaitingReason != null && !_sheetOpen) _askReason();
  }

  /// 화면 갱신용일 뿐이며 시간을 세지 않는다. 시간은 항상 시작 시각과의 차이로 계산한다.
  void _startRefresh() {
    _refresh?.cancel();
    _refresh = Timer.periodic(const Duration(milliseconds: 250), (_) {
      setState(() {});
      _announceGoal();
    });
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
    _goalAnnounced = false;
    if (_session.start()) _startRefresh();
  }

  void _end() {
    _refresh?.cancel();
    _session.end();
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
    if (confirmed) _session.removeLog(log);
  }

  Future<DistractionReason?> _pickReason(String title) {
    return showModalBottomSheet<DistractionReason>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(padding: const EdgeInsets.all(16), child: Text(title)),
              for (final reason in DistractionReason.choices)
                ListTile(
                  title: Text(reason.label),
                  onTap: () => Navigator.pop(sheetContext, reason),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 복귀 직후 방금 이탈의 사유를 묻는다. 고르지 않으면 "미선택"으로 남는다.
  Future<void> _askReason() async {
    _sheetOpen = true;
    final picked = await _pickReason('방금 이탈은 어떤 이유였나요?');
    _sheetOpen = false;
    if (picked != null) {
      _session.setReason(picked);
    } else {
      _session.skipReason();
    }
  }

  Future<void> _editReason(DistractionLog log) async {
    final picked = await _pickReason('이탈 사유 변경');
    if (picked != null) _session.changeReason(log, picked);
  }

  @override
  Widget build(BuildContext context) {
    final running = _session.isRunning;
    return Scaffold(
      appBar: AppBar(title: const Text('집중 타이머')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const SizedBox(height: 8),
            _TimerRing(
              clock: formatClock(_session.focusTime),
              progress: _session.progress,
            ),
            const SizedBox(height: 4),
            Text(_stateLabel()),
            const SizedBox(height: 12),
            GoalPicker(
              goal: _session.goal,
              enabled: !running,
              onChanged: _session.setGoal,
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: running ? null : _start,
                  child: const Text('공부 시작'),
                ),
                if (running)
                  FilledButton.tonal(
                    onPressed: _session.isOnBreak
                        ? _session.endBreak
                        : _session.startBreak,
                    child: Text(_session.isOnBreak ? '휴식 끝' : '휴식 시작'),
                  ),
                OutlinedButton(
                  onPressed: running ? _confirmEnd : null,
                  child: const Text('종료'),
                ),
              ],
            ),
            if (_session.state == SessionState.ended)
              TextButton(
                onPressed: _showSummary,
                child: const Text('세션 요약 보기'),
              ),
            const SizedBox(height: 12),
            _Summary(session: _session),
            const SizedBox(height: 8),
            Expanded(
              child: _LogList(
                logs: _session.logs,
                onEdit: _editReason,
                onDelete: _confirmDelete,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _stateLabel() {
    final goal = _session.goal;
    return switch (_session.state) {
      SessionState.idle => '시작 전',
      SessionState.running when _session.isOnBreak =>
        '휴식 중 · ${formatAway(_session.currentBreak)}',
      SessionState.running when goal == null => '집중 중',
      SessionState.running when _session.goalReached => '목표 달성 · 계속 집중 중',
      SessionState.running =>
        '집중 중 · 목표 ${goal!.inMinutes}분의 '
            '${(_session.progress! * 100).floor()}%',
      SessionState.ended => '종료됨',
    };
  }
}

/// 경과 시간을 가운데에 두고, 목표가 있으면 둘레에 진행률을 그린다.
class _TimerRing extends StatelessWidget {
  const _TimerRing({required this.clock, required this.progress});

  final String clock;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox.square(
      dimension: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (progress != null)
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 10,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: FittedBox(
              child: Text(
                clock,
                style: theme.textTheme.displayMedium?.copyWith(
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

class _Summary extends StatelessWidget {
  const _Summary({required this.session});

  final FocusSession session;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _Stat(label: '확정 이탈', value: '${session.confirmedCount}회'),
            _Stat(label: '제외', value: '${session.excludedCount}회'),
            _Stat(label: '미확정', value: '${session.undecidedCount}회'),
            _Stat(label: '총 이탈', value: formatAway(session.totalAway)),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: Theme.of(context).textTheme.titleMedium),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _LogList extends StatelessWidget {
  const _LogList({
    required this.logs,
    required this.onEdit,
    required this.onDelete,
  });

  final List<DistractionLog> logs;
  final ValueChanged<DistractionLog> onEdit;
  final ValueChanged<DistractionLog> onDelete;

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return const Center(child: Text('아직 이탈 기록이 없습니다'));
    }
    return ListView.builder(
      itemCount: logs.length,
      itemBuilder: (context, index) {
        final log = logs[index];
        return ListTile(
          title: Text(
            '${formatTimeOfDay(log.leftAt)} 이탈 · '
            '${formatAway(log.duration ?? Duration.zero)}',
          ),
          subtitle: Text(log.reason.label),
          onTap: () => onEdit(log),
          trailing: IconButton(
            tooltip: '삭제',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => onDelete(log),
          ),
        );
      },
    );
  }
}
