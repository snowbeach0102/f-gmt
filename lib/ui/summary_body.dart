import 'package:flutter/material.dart';

import '../core/format.dart';
import '../session/coaching.dart';
import '../session/session_summary.dart';
import 'app_theme.dart';
import 'reason_style.dart';

/// 세션 요약의 본문. 종료 직후 창과 기록 상세 화면이 같이 쓴다.
class SessionSummaryBody extends StatelessWidget {
  const SessionSummaryBody({
    super.key,
    required this.summary,
    required this.focusTime,
    this.breakTotal = Duration.zero,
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
    final colors = AppColors.of(context);
    final goal = this.goal;
    final tip = coachingFor(summary);
    final rows = <_RowData>[
      _RowData('총 시간', formatSpan(focusTime)),
      if (breakTotal > Duration.zero) _RowData('휴식', formatSpan(breakTotal)),
      if (goal != null)
        _RowData(
          '목표',
          focusTime >= goal
              ? '${goal.inMinutes}분 달성'
              : '${goal.inMinutes}분 중 ${formatSpan(focusTime)}',
        ),
      _RowData('확정 이탈', '${summary.confirmedCount}회'),
      _RowData(
        '평균 이탈 시간',
        summary.averageAway == null ? '-' : formatAway(summary.averageAway!),
      ),
      _RowData('가장 긴 집중 구간', formatSpan(summary.longestStretch)),
      if (summary.confirmedCount > 0) ...[
        _RowData(
          '복귀 후 평균 집중 구간',
          summary.afterReturnAverage == null
              ? '-'
              : formatSpan(summary.afterReturnAverage!),
        ),
        _RowData('마지막 복귀 후 집중', formatSpan(summary.lastStretch!)),
      ],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Headline(text: _headline, noAway: summary.averageAway == null),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: colors.border),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(),
                _Row(label: rows[i].label, value: rows[i].value),
              ],
            ],
          ),
        ),
        if (summary.reasonShares.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            '이탈 이유',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (final share in summary.reasonShares) ReasonBar(share: share),
        ],
        if (tip != null) ...[
          const SizedBox(height: 16),
          _CoachingCard(tip: tip),
        ],
      ],
    );
  }
}

class _RowData {
  const _RowData(this.label, this.value);

  final String label;
  final String value;
}

/// 요약 맨 위의 한 줄. 몇 번 나갔는지보다 얼마나 빨리 돌아왔는지를 먼저 말한다.
class _Headline extends StatelessWidget {
  const _Headline({required this.text, required this.noAway});

  final String text;
  final bool noAway;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.focusSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            noAway ? Icons.check_circle_outline : Icons.replay,
            color: colors.focus,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: colors.focus,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(width: 12),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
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
    final colors = AppColors.of(context);
    final accent = tip.isPraise ? colors.focus : colors.rest;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tip.isPraise ? colors.focusSoft : colors.restSoft,
        borderRadius: BorderRadius.circular(16),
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
                color: accent,
              ),
              const SizedBox(width: 6),
              Text(
                tip.isPraise ? '잘하고 있어요' : '다음엔 이렇게 해 볼까요?',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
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
          Text(
            '이번 세션 기록만 본 참고용 제안이에요.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 이탈 이유 한 줄: 아이콘 · 이름·횟수·비율 · 비율 막대. 요약과 통계가 함께 쓴다.
class ReasonBar extends StatelessWidget {
  const ReasonBar({super.key, required this.share});

  final ReasonShare share;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final tone = reasonTone(colors, share.reason.category);
    final percent = (share.share * 100).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          ReasonBadge(reason: share.reason, size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${share.reason.label} · ${share.count}회 ($percent%)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 5),
                LinearProgressIndicator(
                  value: share.share,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(99),
                  color: tone.fg,
                  backgroundColor: colors.neutralSoft,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
