import 'package:flutter/material.dart';

import '../core/format.dart';
import '../session/coaching.dart';
import '../session/session_summary.dart';

/// 세션이 끝난 직후와 "세션 요약 보기"에서 띄우는 요약 창.
Future<void> showSessionSummary(
  BuildContext context, {
  required SessionSummary summary,
  required Duration focusTime,
  Duration breakTotal = Duration.zero,
  Duration? goal,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _SessionSummaryDialog(
      summary: summary,
      focusTime: focusTime,
      breakTotal: breakTotal,
      goal: goal,
    ),
  );
}

class _SessionSummaryDialog extends StatelessWidget {
  const _SessionSummaryDialog({
    required this.summary,
    required this.focusTime,
    required this.breakTotal,
    this.goal,
  });

  final SessionSummary summary;

  /// 휴식을 뺀 시간.
  final Duration focusTime;
  final Duration breakTotal;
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
    final tip = coachingFor(summary);
    return AlertDialog(
      title: const Text('세션 요약'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_headline, style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
            _Row(label: '총 시간', value: formatSpan(focusTime)),
            if (breakTotal > Duration.zero)
              _Row(label: '휴식', value: formatSpan(breakTotal)),
            if (goal != null)
              _Row(
                label: '목표',
                value: focusTime >= goal
                    ? '${goal.inMinutes}분 달성'
                    : '${goal.inMinutes}분 중 ${formatSpan(focusTime)}',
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
            if (summary.confirmedCount > 0) ...[
              _Row(
                label: '복귀 후 평균 집중 구간',
                value: summary.afterReturnAverage == null
                    ? '-'
                    : formatSpan(summary.afterReturnAverage!),
              ),
              _Row(
                label: '마지막 복귀 후 집중',
                value: formatSpan(summary.lastStretch!),
              ),
            ],
            if (summary.reasonShares.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('이탈 이유', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              for (final share in summary.reasonShares)
                _ReasonBar(share: share),
            ],
            if (tip != null) ...[
              const SizedBox(height: 16),
              _CoachingCard(tip: tip),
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

class _CoachingCard extends StatelessWidget {
  const _CoachingCard({required this.tip});

  final CoachingTip tip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                tip.isPraise
                    ? Icons.thumb_up_outlined
                    : Icons.lightbulb_outline,
                size: 18,
              ),
              const SizedBox(width: 6),
              Text(
                tip.isPraise ? '잘하고 있어요' : '다음엔 이렇게 해 볼까요?',
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(tip.message),
          if (tip.extra != null) ...[
            const SizedBox(height: 8),
            Text(tip.extra!),
          ],
          const SizedBox(height: 8),
          Text('이번 세션 기록만 본 참고용 제안이에요.', style: theme.textTheme.bodySmall),
        ],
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
