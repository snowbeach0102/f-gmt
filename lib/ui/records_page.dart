import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/logical_day.dart';
import '../data/study_store.dart';
import '../models/study_memo.dart';
import '../models/study_record.dart';
import 'app_theme.dart';
import 'empty_state.dart';
import 'record_detail_page.dart';
import 'settings_page.dart';
import 'subject_style.dart';

/// 기록 탭: 지난 공부(날짜별)와 공부하다 적어 둔 질문 메모를 모아 본다.
class RecordsPage extends StatefulWidget {
  const RecordsPage({super.key, required this.store, this.now});

  final StudyStore store;

  /// 날짜 머리글의 "오늘"을 정할 시각. 테스트에서 고정할 때만 넣는다.
  final DateTime Function()? now;

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  /// 0: 공부 기록, 1: 질문 메모
  int _tab = 0;

  StudyStore get _store => widget.store;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('기록'),
        actions: [SettingsButton(store: _store)],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListenableBuilder(
              listenable: _store,
              builder: (context, _) {
                final unresolved = _store.memos
                    .where((m) => !m.resolved)
                    .length;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: [
                          const ButtonSegment(value: 0, label: Text('공부 기록')),
                          ButtonSegment(
                            value: 1,
                            label: Text(
                              unresolved == 0 ? '질문 메모' : '질문 메모 $unresolved',
                            ),
                          ),
                        ],
                        selected: {_tab},
                        onSelectionChanged: (value) =>
                            setState(() => _tab = value.single),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_tab == 0)
                      ..._sessions(context)
                    else
                      ..._memos(context),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ── 공부 기록 ─────────────────────────────────────

  List<Widget> _sessions(BuildContext context) {
    final records = _store.records;
    if (records.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.menu_book_outlined,
          title: '아직 공부 기록이 없어요',
          message: '타이머에서 공부를 마치면\n여기에 날짜별로 쌓여요.',
        ),
      ];
    }
    final today = logicalDate((widget.now ?? DateTime.now)());
    final groups = <DateTime, List<StudyRecord>>{};
    for (final record in records) {
      groups.putIfAbsent(logicalDate(record.startedAt), () => []).add(record);
    }
    return [
      for (final entry in groups.entries) ...[
        _DayHeader(
          day: entry.key,
          isToday: entry.key == today,
          records: entry.value,
        ),
        const SizedBox(height: 8),
        for (final record in entry.value)
          _RecordCard(
            record: record,
            subjectName: _store.subjectNameOf(record),
            subjectColorIndex: _store.subjectById(record.subjectId)?.colorIndex,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    RecordDetailPage(store: _store, recordId: record.id),
              ),
            ),
          ),
        const SizedBox(height: 10),
      ],
    ];
  }

  // ── 질문 메모 ─────────────────────────────────────

  List<Widget> _memos(BuildContext context) {
    final memos = _store.memos;
    if (memos.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.edit_note,
          title: '적어 둔 질문이 없어요',
          message: '공부하다 막히면 타이머 화면의\n‘막힌 질문 메모’로 적어 두세요.',
        ),
      ];
    }
    final unresolved = memos.where((m) => !m.resolved).length;
    final theme = Theme.of(context);
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          unresolved == 0 ? '질문을 모두 풀었어요' : '아직 안 푼 질문 $unresolved개',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      for (final memo in memos)
        _MemoCard(
          memo: memo,
          onResolved: (value) => _store.setMemoResolved(memo.id, value),
          onDelete: () => _confirmDeleteMemo(context, memo),
          onOpenSession:
              memo.sessionId != null && _store.hasRecord(memo.sessionId!)
              ? () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RecordDetailPage(
                      store: _store,
                      recordId: memo.sessionId!,
                    ),
                  ),
                )
              : null,
        ),
    ];
  }

  Future<void> _confirmDeleteMemo(BuildContext context, StudyMemo memo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('이 질문을 지울까요?'),
        content: const Text('지운 메모는 되돌릴 수 없어요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('지우기'),
          ),
        ],
      ),
    );
    if (ok ?? false) _store.deleteMemo(memo.id);
  }
}

/// 날짜 머리글: 날짜 + 그날 집중 시간 합계와 세션 수.
class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.day,
    required this.isToday,
    required this.records,
  });

  final DateTime day;
  final bool isToday;
  final List<StudyRecord> records;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = records.fold(Duration.zero, (sum, r) => sum + r.focusTime);
    return Row(
      children: [
        Expanded(
          child: Text(
            isToday ? '오늘 · ${formatDay(day)}' : formatDay(day),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          '${formatTotal(total)} · ${records.length}회',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.record,
    required this.subjectName,
    required this.subjectColorIndex,
    required this.onTap,
  });

  final StudyRecord record;
  final String? subjectName;
  final int? subjectColorIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final summary = record.summary;
    final muted = theme.colorScheme.onSurfaceVariant;
    final metaStyle = theme.textTheme.bodySmall?.copyWith(color: muted);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (subjectName != null) ...[
                        SubjectTag(
                          name: subjectName!,
                          color: subjectColor(context, subjectColorIndex ?? 5),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        '${formatHm(record.startedAt)} – ${formatHm(record.endedAt)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '확정 이탈 ${summary.confirmedCount}회',
                            style: metaStyle?.copyWith(
                              color: summary.confirmedCount == 0
                                  ? muted
                                  : colors.away,
                            ),
                          ),
                          if (record.breakTotal > Duration.zero)
                            Text(
                              '휴식 ${formatTotal(record.breakTotal)}',
                              style: metaStyle,
                            ),
                          if (record.goalReached)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  size: 14,
                                  color: colors.focus,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '목표 달성',
                                  style: metaStyle?.copyWith(
                                    color: colors.focus,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatTotal(record.focusTime),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.focus,
                      ),
                    ),
                    Text('집중', style: metaStyle),
                  ],
                ),
                Icon(Icons.chevron_right, color: muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MemoCard extends StatelessWidget {
  const _MemoCard({
    required this.memo,
    required this.onResolved,
    required this.onDelete,
    required this.onOpenSession,
  });

  final StudyMemo memo;
  final ValueChanged<bool> onResolved;
  final VoidCallback onDelete;

  /// 이 메모를 적은 공부 기록이 남아 있을 때만 있다.
  final VoidCallback? onOpenSession;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final when =
        '${formatDay(logicalDate(memo.createdAt))} ${formatHm(memo.createdAt)}';
    final where = memo.subjectName == null
        ? when
        : '${memo.subjectName} · $when';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.border),
        ),
        child: InkWell(
          onTap: onOpenSession,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: memo.resolved,
                  onChanged: (value) => onResolved(value ?? false),
                  shape: const CircleBorder(),
                  activeColor: colors.focus,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          memo.text,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: memo.resolved ? muted : null,
                            decoration: memo.resolved
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          where,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '질문 지우기',
                  icon: const Icon(Icons.delete_outline),
                  color: muted,
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
