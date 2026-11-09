import 'dart:async';

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../models/distraction_log.dart';
import '../models/distraction_reason.dart';
import '../session/focus_session.dart';
import 'app_theme.dart';
import 'goal_picker.dart';
import 'reason_style.dart';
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

  Future<DistractionReason?> _pickReason(String title, {String? hint}) {
    return showModalBottomSheet<DistractionReason>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                child: Text(
                  title,
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (hint != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                  child: Text(
                    hint,
                    style: Theme.of(sheetContext).textTheme.bodySmall?.copyWith(
                      color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              for (final reason in DistractionReason.choices)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: ReasonBadge(reason: reason, size: 38),
                  title: Text(
                    reason.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: reason.category == ReasonCategory.excluded
                      ? const Text('이탈 횟수에서는 빼요')
                      : null,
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
    final picked = await _pickReason(
      '방금 이탈은 어떤 이유였나요?',
      hint: "고르지 않고 닫으면 '미선택'으로 남아요.",
    );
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
    final colors = AppColors.of(context);
    final onBreak = _session.isOnBreak;
    final tone = !running
        ? (fg: colors.neutral, bg: colors.neutralSoft)
        : onBreak
        ? (fg: colors.rest, bg: colors.restSoft)
        : (fg: colors.focus, bg: colors.focusSoft);
    const tall = Size(0, 52);

    return Scaffold(
      appBar: AppBar(title: const Text('집중 타이머')),
      body: SafeArea(
        top: false,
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
                      clock: formatClock(_session.focusTime),
                      progress: _session.progress,
                      color: tone.fg,
                      track: running ? tone.bg : colors.neutralSoft,
                    ),
                    const SizedBox(height: 14),
                    _StatePill(
                      label: _stateLabel(),
                      color: tone.fg,
                      background: tone.bg,
                    ),
                    const SizedBox(height: 16),
                    GoalPicker(
                      goal: _session.goal,
                      enabled: !running,
                      onChanged: _session.setGoal,
                    ),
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
                _LogTile(
                  log: log,
                  onEdit: () => _editReason(log),
                  onDelete: () => _confirmDelete(log),
                ),
            ],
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: _Stat(
                  label: '확정 이탈',
                  value: '${session.confirmedCount}회',
                  color: colors.away,
                ),
              ),
              const VerticalDivider(),
              Expanded(
                child: _Stat(
                  label: '제외',
                  value: '${session.excludedCount}회',
                  color: colors.neutral,
                ),
              ),
              const VerticalDivider(),
              Expanded(
                child: _Stat(
                  label: '미확정',
                  value: '${session.undecidedCount}회',
                  color: colors.rest,
                ),
              ),
              const VerticalDivider(),
              Expanded(
                child: _Stat(
                  label: '총 이탈',
                  value: formatAway(session.totalAway),
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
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

class _LogTile extends StatelessWidget {
  const _LogTile({
    required this.log,
    required this.onEdit,
    required this.onDelete,
  });

  final DistractionLog log;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.border),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
          leading: ReasonBadge(reason: log.reason),
          // 알림 목록처럼 이유를 먼저, 나간 시각과 시간을 아래에 둔다.
          title: Text(
            log.reason.label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${formatTimeOfDay(log.leftAt)} 이탈 · '
            '${formatAway(log.duration ?? Duration.zero)}',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          onTap: onEdit,
          trailing: IconButton(
            tooltip: '삭제',
            icon: const Icon(Icons.delete_outline),
            color: theme.colorScheme.onSurfaceVariant,
            onPressed: onDelete,
          ),
        ),
      ),
    );
  }
}
