import 'package:flutter/material.dart';

import '../core/format.dart';
import '../session/session_summary.dart';

/// 세션이 끝난 직후와 "세션 요약 보기"에서 띄우는 요약 창.
Future<void> showSessionSummary(
  BuildContext context, {
  required SessionSummary summary,
  required Duration elapsed,
  Duration? goal,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _SessionSummaryDialog(
      summary: summary,
      elapsed: elapsed,
      goal: goal,
    ),
  );
}

class _SessionSummaryDialog extends StatelessWidget {
  const _SessionSummaryDialog({
    required this.summary,
    required this.elapsed,
    this.goal,
  });

  final SessionSummary summary;
  final Duration elapsed;
  final Duration? goal;

  String get _headline {
    final average = summary.averageAway;
    if (average == null) return '끝까지 집중했어요';
    return '평균 ${formatAway(average)} 만에 돌아왔어요';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = this.goal;
    return AlertDialog(
      title: const Text('세션 요약'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_headline, style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
            _Row(label: '총 시간', value: formatSpan(elapsed)),
            if (goal != null)
              _Row(
                label: '목표',
                value: elapsed >= goal
                    ? '${goal.inMinutes}분 달성'
                    : '${goal.inMinutes}분 중 ${formatSpan(elapsed)}',
              ),
            _Row(label: '확정 이탈', value: '${summary.confirmedCount}회'),
            _Row(
              label: '평균 이탈 시간',
              value: summary.averageAway == null
                  ? '-'
                  : formatAway(summary.averageAway!),
            ),
            _Row(
              label: '가장 긴 집중 구간',
              value: formatSpan(summary.longestStretch),
            ),
            if (summary.reasonShares.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('이탈 이유', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              for (final share in summary.reasonShares)
                _ReasonBar(share: share),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('닫기'),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [Text(label), Text(value)],
      ),
    );
  }
}

class _ReasonBar extends StatelessWidget {
  const _ReasonBar({required this.share});

  final ReasonShare share;

  @override
  Widget build(BuildContext context) {
    final percent = (share.share * 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${share.reason.label} · ${share.count}회 ($percent%)'),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: share.share),
        ],
      ),
    );
  }
}
