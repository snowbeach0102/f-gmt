import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/study_store.dart';
import '../models/distraction_log.dart';
import '../stats/stats_calculator.dart';
import 'app_theme.dart';
import 'empty_state.dart';
import 'settings_page.dart';
import 'subject_style.dart';
import 'summary_body.dart';

/// 통계 탭: 고른 기간 동안의 집중 시간과 이탈 습관을 모아 보여 준다.
///
/// 이탈 이유·시간대는 "확정 이탈"만 센다. 원인을 단정하지 않고 관찰한 것만 말한다.
class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.store, this.now});

  final StudyStore store;

  /// 테스트에서 "오늘"을 고정할 때만 넣는다.
  final DateTime Function()? now;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  StatsRange _range = StatsRange.week;

  static String _rangeLabel(StatsRange range) => switch (range) {
    StatsRange.today => '오늘',
    StatsRange.week => '최근 7일',
    StatsRange.month => '최근 30일',
  };

  static String _previousLabel(StatsRange range) => switch (range) {
    StatsRange.today => '어제',
    StatsRange.week => '그 전 7일',
    StatsRange.month => '그 전 30일',
  };

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(
        title: const Text('통계'),
        actions: [SettingsButton(store: store)],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListenableBuilder(
              listenable: store,
              builder: (context, _) {
                final stats = computeStats(
                  store.records,
                  _range,
                  now: (widget.now ?? DateTime.now)(),
                  subjectNameOf: store.subjectNameOf,
                );
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<StatsRange>(
                        showSelectedIcon: false,
                        segments: [
                          for (final range in StatsRange.values)
                            ButtonSegment(
                              value: range,
                              label: Text(_rangeLabel(range)),
                            ),
                        ],
                        selected: {_range},
                        onSelectionChanged: (value) =>
                            setState(() => _range = value.single),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (stats.isEmpty)
                      EmptyState(
                        icon: Icons.bar_chart_outlined,
                        title: '${_rangeLabel(_range)}에는 기록이 없어요',
                        message: '공부를 마치면 여기에\n집중 시간과 이탈 습관이 모여요.',
                      )
                    else
                      ..._content(context, stats),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, StudyStats stats) {
    final store = widget.store;
    final insights = insightsFor(stats);
    final hasSubjects = stats.subjects.any((s) => s.subjectId != null);
    return [
      _OverviewCard(stats: stats, previousLabel: _previousLabel(_range)),
      if (_range != StatsRange.today) ...[
        const SizedBox(height: 12),
        _Section(
          title: '하루별 집중 시간',
          child: _DailyBars(stats: stats),
        ),
      ],
      if (insights.isNotEmpty) ...[
        const SizedBox(height: 12),
        _InsightCard(lines: insights),
      ],
      if (stats.confirmedCount > 0) ...[
        const SizedBox(height: 12),
        _Section(
          title: '이탈 이유',
          caption:
              '확정 이탈 ${stats.confirmedCount}회 기준이에요. '
              '제외 ${stats.excludedCount}회·미확정 ${stats.undecidedCount}회는 빼고 셌어요.',
          child: Column(
            children: [
              for (final share in stats.reasonShares) ReasonBar(share: share),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Section(
          title: '이탈이 잦은 시간대',
          child: _HourBars(counts: stats.hourBuckets, peak: stats.peakBucket),
        ),
      ],
      if (stats.mission.hasMission) ...[
        const SizedBox(height: 12),
        _MissionCard(mission: stats.mission),
      ],
      if (hasSubjects) ...[
        const SizedBox(height: 12),
        _Section(
          title: '과목별 집중 시간',
          child: _SubjectBars(
            stats: stats,
            colorIndexOf: (id) =>
                id == null ? null : store.subjectById(id)?.colorIndex,
          ),
        ),
      ],
    ];
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.caption});

  final String title;
  final String? caption;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (caption != null) ...[
              const SizedBox(height: 2),
              Text(
                caption!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// 맨 위 카드: 총 집중 시간과 앞 기간과의 차이, 그 아래 핵심 숫자 셋.
class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.stats, required this.previousLabel});

  final StudyStats stats;
  final String previousLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final delta = stats.totalFocus - stats.previousFocus;
    final hasPrevious = stats.previousFocus > Duration.zero;
    final up = !delta.isNegative;

    final kpis = [
      _Kpi(label: '공부 횟수', value: '${stats.sessionCount}회'),
      _Kpi(
        label: '확정 이탈',
        value: '${stats.confirmedCount}회',
        color: stats.confirmedCount == 0 ? null : colors.away,
      ),
      _Kpi(
        label: '평균 이탈',
        value: stats.averageAway == null ? '-' : formatAway(stats.averageAway!),
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '총 집중 시간',
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 4),
            Text(
              formatTotal(stats.totalFocus),
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.focus,
              ),
            ),
            if (hasPrevious) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    up ? Icons.arrow_upward : Icons.arrow_downward,
                    size: 16,
                    color: up ? colors.focus : muted,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      '$previousLabel보다 ${formatTotal(delta.abs())} '
                      '${up ? '더' : '덜'} 했어요',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: up ? colors.focus : muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                for (var i = 0; i < kpis.length; i++)
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: i == 0
                            ? null
                            : Border(left: BorderSide(color: colors.border)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: kpis[i],
                      ),
                    ),
                  ),
              ],
            ),
            if (stats.averageAfterReturn != null) ...[
              const SizedBox(height: 14),
              Text(
                '이탈에서 돌아온 뒤 평균 ${formatSpan(stats.averageAfterReturn!)} 집중했어요.',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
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
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// 복귀 미션을 마친 이탈 / 건너뛴 이탈 / 미션이 없던 이탈을 나란히 놓는다.
///
/// 3분 이상 확정 이탈끼리만 견준다(미션은 3분에 시작하므로 짧은 이탈은 미션이 나올 수 없다).
/// 미션이 한 번도 안 떴으면 이 카드는 보이지 않는다. 원인이나 효과를 단정하지 않는다.
class _MissionCard extends StatelessWidget {
  const _MissionCard({required this.mission});

  final MissionComparison mission;

  static const _labels = {
    MissionOutcome.done: '마침',
    MissionOutcome.skipped: '건너뜀',
    MissionOutcome.none: '미션 없음',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final skipped = mission.of(MissionOutcome.skipped).count;
    final observation = missionObservation(mission);

    Widget cell(String text, {bool header = false, bool strong = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style:
                (header
                        ? theme.textTheme.bodySmall
                        : theme.textTheme.bodyMedium)
                    ?.copyWith(
                      color: header ? muted : null,
                      fontWeight: strong ? FontWeight.w800 : null,
                    ),
          ),
        ),
      );
    }

    Widget label(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(color: muted),
      ),
    );

    TableRow row(String title, String Function(MissionGroup group) value) {
      return TableRow(
        children: [
          label(title),
          for (final outcome in MissionOutcome.values)
            cell(value(mission.of(outcome)), strong: true),
        ],
      );
    }

    return _Section(
      title: '복귀 미션',
      caption:
          '3분 이상 확정 이탈 ${mission.eligibleCount}회 기준이에요.\n'
          '미션이 뜬 ${mission.shownCount}회 중 $skipped회는 건너뛰었어요.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Table(
            columnWidths: const {
              0: FlexColumnWidth(1.25),
              1: FlexColumnWidth(),
              2: FlexColumnWidth(),
              3: FlexColumnWidth(),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                children: [
                  const SizedBox.shrink(),
                  for (final outcome in MissionOutcome.values)
                    cell(_labels[outcome]!, header: true),
                ],
              ),
              row('이탈', (g) => '${g.count}회'),
              row(
                '평균 이탈',
                (g) => g.averageAway == null ? '-' : formatAway(g.averageAway!),
              ),
              row(
                '복귀 후 집중',
                (g) => g.averageAfterReturn == null
                    ? '-'
                    : formatSpan(g.averageAfterReturn!),
              ),
            ],
          ),
          if (observation != null) ...[
            const SizedBox(height: 10),
            Text(
              // "이름: 값" 꼴이라 이름 뒤에서 줄을 나눈다(숫자와 단위 사이에서 끊기지 않게).
              observation.replaceFirst(': ', ':\n'),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            '이탈 시간은 미션을 마치는 순간 끝나서, 미션 쪽이 짧게 나오는 건 자연스러워요. '
            '복귀 후 집중은 돌아온 뒤 다음 이탈까지의 평균이에요. 기록만 본 참고용이에요.',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}

/// 관찰한 사실을 한두 문장으로. 판단하거나 원인을 단정하지 않는다.
class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.restSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline, size: 18, color: colors.rest),
              const SizedBox(width: 6),
              Text(
                '이렇게 보였어요',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.rest,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(line),
            ),
          const SizedBox(height: 4),
          Text(
            '기록만 본 참고용이에요.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 하루별 집중 시간 막대. 오늘만 진하게 칠하고, 가장 많이 한 날을 아래에 적어 준다.
class _DailyBars extends StatelessWidget {
  const _DailyBars({required this.stats});

  final StudyStats stats;

  static const _height = 112.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final days = stats.days;
    final maxFocus = days.fold(
      Duration.zero,
      (m, d) => d.focus > m ? d.focus : m,
    );
    final month = days.length > 7;
    final best = maxFocus == Duration.zero
        ? null
        : days.firstWhere((d) => d.focus == maxFocus);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: _height + 22,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: month ? 1 : 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          height: _height,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: maxFocus == Duration.zero
                                  ? 0
                                  : (days[i].focus.inMilliseconds /
                                            maxFocus.inMilliseconds)
                                        .clamp(0.0, 1.0),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: i == days.length - 1
                                      ? colors.focus
                                      : colors.focus.withValues(alpha: 0.45),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                                child: const SizedBox(width: double.infinity),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 18,
                          child: _axisLabel(
                            theme,
                            muted,
                            days[i].day,
                            i,
                            days.length,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (best != null) ...[
          const SizedBox(height: 10),
          Text(
            '가장 많이 한 날: ${formatDay(best.day)} · ${formatTotal(best.focus)}',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ],
    );
  }

  /// 일주일은 요일을 모두, 한 달은 5일마다 날짜를 적는다.
  Widget _axisLabel(
    ThemeData theme,
    Color muted,
    DateTime day,
    int index,
    int count,
  ) {
    final month = count > 7;
    final show = !month || index % 5 == 0 || index == count - 1;
    if (!show) return const SizedBox.shrink();
    // 한 달 막대는 한 칸이 좁아서, 글자는 칸 밖으로 넘쳐도 좋으니 줄이지 않고 그린다.
    return OverflowBox(
      maxWidth: 48,
      child: Text(
        month ? formatShortDay(day) : formatWeekday(day),
        softWrap: false,
        style: theme.textTheme.bodySmall?.copyWith(
          color: index == count - 1 ? theme.colorScheme.onSurface : muted,
          fontWeight: index == count - 1 ? FontWeight.w800 : null,
        ),
      ),
    );
  }
}

/// 4시간 단위 이탈 횟수. 가장 많은 구간만 붉은 갈색으로 두드러지게 한다.
class _HourBars extends StatelessWidget {
  const _HourBars({required this.counts, required this.peak});

  final List<int> counts;
  final int? peak;

  static const _height = 80.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final maxCount = counts.fold(0, (m, c) => c > m ? c : m);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < counts.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                children: [
                  SizedBox(
                    height: _height,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: counts[i] == 0
                          ? const SizedBox.shrink()
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '${counts[i]}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: i == peak ? colors.away : muted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  height: (_height - 20) * counts[i] / maxCount,
                                  decoration: BoxDecoration(
                                    color: i == peak
                                        ? colors.away
                                        : colors.away.withValues(alpha: 0.4),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${i * 4}~${i * 4 + 4}',
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SubjectBars extends StatelessWidget {
  const _SubjectBars({required this.stats, required this.colorIndexOf});

  final StudyStats stats;
  final int? Function(String? subjectId) colorIndexOf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final top = stats.subjects.first.focus.inMilliseconds;
    return Column(
      children: [
        for (final subject in stats.subjects)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SubjectDot(
                  color: subject.subjectId == null
                      ? colors.neutral
                      : subjectColor(
                          context,
                          colorIndexOf(subject.subjectId) ?? 5,
                        ),
                  size: 12,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              subject.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            formatTotal(subject.focus),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      LinearProgressIndicator(
                        value: top == 0
                            ? 0
                            : subject.focus.inMilliseconds / top,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(99),
                        color: subject.subjectId == null
                            ? colors.neutral
                            : subjectColor(
                                context,
                                colorIndexOf(subject.subjectId) ?? 5,
                              ),
                        backgroundColor: colors.neutralSoft,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
