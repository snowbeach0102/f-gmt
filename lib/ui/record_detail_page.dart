import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/logical_day.dart';
import '../data/study_store.dart';
import '../models/distraction_reason.dart';
import '../models/study_record.dart';
import '../models/subject.dart';
import 'app_theme.dart';
import 'log_tile.dart';
import 'reason_sheet.dart';
import 'subject_style.dart';
import 'summary_body.dart';

/// 지난 공부 한 번의 자세한 모습: 흐름 막대, 요약, 이탈 목록, 그때 적은 질문.
class RecordDetailPage extends StatelessWidget {
  const RecordDetailPage({
    super.key,
    required this.store,
    required this.recordId,
  });

  final StudyStore store;
  final String recordId;

  StudyRecord? get _record {
    for (final record in store.records) {
      if (record.id == recordId) return record;
    }
    return null;
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('이 기록을 삭제할까요?'),
        content: const Text('삭제한 기록은 되돌릴 수 없어요. 통계에서도 빠져요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (!(ok ?? false)) return;
    store.deleteRecord(recordId);
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _changeSubject(BuildContext context, StudyRecord record) async {
    final pick = await showModalBottomSheet<_SubjectPick>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text(
                  '과목 바꾸기',
                  style: Theme.of(sheetContext).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.block),
                title: const Text('과목 없음'),
                selected: record.subjectId == null,
                onTap: () =>
                    Navigator.pop(sheetContext, const _SubjectPick(null)),
              ),
              for (final subject in store.subjects)
                ListTile(
                  leading: SubjectDot(
                    color: subjectColor(sheetContext, subject.colorIndex),
                    size: 14,
                  ),
                  title: Text(subject.name),
                  selected: record.subjectId == subject.id,
                  onTap: () =>
                      Navigator.pop(sheetContext, _SubjectPick(subject)),
                ),
              if (store.subjects.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    '만들어 둔 과목이 없어요. 설정이나 타이머 화면에서 추가할 수 있어요.',
                    style: Theme.of(sheetContext).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (pick != null) store.changeRecordSubject(record.id, pick.subject);
  }

  Future<void> _changeReason(
    BuildContext context,
    StudyRecord record,
    int i,
  ) async {
    final picked = await showReasonSheet(context, title: '이탈 사유 변경');
    if (picked == null) return;
    record.logs[i].reason = picked;
    store.updateRecordLogs(record.id, record.logs);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final record = _record;
        if (record == null) {
          // 지우고 나서 화면이 닫히는 짧은 순간에만 보인다.
          return const Scaffold(body: SizedBox.shrink());
        }
        final theme = Theme.of(context);
        final subjectName = store.subjectNameOf(record);
        final colorIndex = store.subjectById(record.subjectId)?.colorIndex;
        final memos = [
          for (final memo in store.memos)
            if (memo.sessionId == record.id) memo,
        ];
        return Scaffold(
          appBar: AppBar(
            title: Text(formatDay(logicalDate(record.startedAt))),
            actions: [
              IconButton(
                tooltip: '기록 삭제',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${formatHm(record.startedAt)} – ${formatHm(record.endedAt)}',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${formatTotal(record.focusTime)} 집중',
                                        style: theme.textTheme.headlineSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.of(context)
                                                  .focus,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                  ),
                                  onPressed: () =>
                                      _changeSubject(context, record),
                                  icon: subjectName == null
                                      ? const Icon(
                                          Icons.label_outline,
                                          size: 18,
                                        )
                                      : SubjectDot(
                                          color: subjectColor(
                                            context,
                                            colorIndex ?? 5,
                                          ),
                                        ),
                                  label: Text(
                                    subjectName ?? '과목 없음',
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            _Timeline(record: record),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SessionSummaryBody(
                      summary: record.summary,
                      focusTime: record.focusTime,
                      breakTotal: record.breakTotal,
                      goal: record.goal,
                    ),
                    if (record.logs.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          '이탈 기록 ${record.logs.length}건',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      for (var i = 0; i < record.logs.length; i++)
                        DistractionLogTile(
                          log: record.logs[i],
                          onEdit: () => _changeReason(context, record, i),
                        ),
                    ],
                    if (memos.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          '이때 적어 둔 질문',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      for (final memo in memos)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Card(
                            child: CheckboxListTile(
                              value: memo.resolved,
                              onChanged: (value) => store.setMemoResolved(
                                memo.id,
                                value ?? false,
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                              activeColor: AppColors.of(context).focus,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                              title: Text(
                                memo.text,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  decoration: memo.resolved
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(formatHm(memo.createdAt)),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 과목 고르는 시트의 결과. 취소(null)와 "과목 없음"을 구분하려고 한 번 감싼다.
class _SubjectPick {
  const _SubjectPick(this.subject);

  final Subject? subject;
}

/// 세션 전체를 가로 막대 하나로 그린다. 집중은 청록, 휴식은 호박색,
/// 확정 이탈은 붉은 갈색, 그 밖의 이탈은 회색으로 칠해 어디서 흐름이 끊겼는지 한눈에 본다.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.record});

  final StudyRecord record;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final total = record.elapsed.inMilliseconds;
    final muted = theme.colorScheme.onSurfaceVariant;

    final spans = <({DateTime start, DateTime end, Color color})>[
      for (final span in record.breaks)
        (start: span.startedAt, end: span.endedAt, color: colors.rest),
      for (final log in record.logs)
        if (log.returnedAt != null)
          (
            start: log.leftAt,
            end: log.returnedAt!,
            color: log.reason.category == ReasonCategory.confirmed
                ? colors.away
                : colors.neutral,
          ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '이 세션의 흐름',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 16,
                width: width,
                child: Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: colors.focus)),
                    if (total > 0)
                      for (final span in spans)
                        Positioned(
                          left:
                              (span.start.difference(record.startedAt))
                                  .inMilliseconds /
                              total *
                              width,
                          width:
                              (span.end.difference(span.start).inMilliseconds /
                                      total *
                                      width)
                                  .clamp(3.0, width),
                          top: 0,
                          bottom: 0,
                          child: ColoredBox(color: span.color),
                        ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              formatHm(record.startedAt),
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const Spacer(),
            Text(
              formatHm(record.endedAt),
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            _LegendDot(color: colors.focus, label: '집중'),
            if (record.breaks.isNotEmpty)
              _LegendDot(color: colors.rest, label: '휴식'),
            if (record.logs.any(
              (l) => l.reason.category == ReasonCategory.confirmed,
            ))
              _LegendDot(color: colors.away, label: '이탈'),
            if (record.logs.any(
              (l) => l.reason.category != ReasonCategory.confirmed,
            ))
              _LegendDot(color: colors.neutral, label: '제외·미확정'),
          ],
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SubjectDot(color: color, size: 9),
        const SizedBox(width: 5),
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
