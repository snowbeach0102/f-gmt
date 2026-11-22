import '../models/break_span.dart';
import '../models/distraction_log.dart';
import '../models/distraction_reason.dart';

/// 확정 이탈의 사유별 건수와 비중.
class ReasonShare {
  const ReasonShare({
    required this.reason,
    required this.count,
    required this.share,
  });

  final DistractionReason reason;
  final int count;

  /// 확정 이탈 전체에서 차지하는 비율 (0~1).
  final double share;
}

/// 집중 구간을 계산할 때 쓰는 "자리를 비운 시간" 한 건 (이탈 또는 휴식).
class _Gap {
  const _Gap(this.start, this.end, {this.confirmedLog});

  final DateTime start;
  final DateTime end;

  /// 확정 이탈이면 그 기록. 이 경우에만 집중 구간을 끊는다.
  final DistractionLog? confirmedLog;
}

/// 세션 종료 후 보여 주는 회복 중심 요약.
///
/// 집중 구간은 확정 이탈로만 끊는다. 확정이 아닌 이탈(제외·미확정)과 휴식은
/// 구간을 끊지 않고 그 시간만 뺀다. 세션 종료로 끊긴 마지막 구간도 가장 긴
/// 구간 후보에는 포함하되, 복귀 후 평균에서는 빼고 따로 보여 준다.
class SessionSummary {
  const SessionSummary._({
    required this.confirmedCount,
    required this.averageAway,
    required this.longestStretch,
    required this.afterReturnAverage,
    required this.lastStretch,
    required this.reasonShares,
    required this.afterReturnByLog,
  });

  factory SessionSummary.from({
    required DateTime startedAt,
    required DateTime endedAt,
    required List<DistractionLog> logs,
    List<BreakSpan> breaks = const [],
  }) {
    final gaps = <_Gap>[
      for (final log in logs)
        if (log.returnedAt != null)
          _Gap(
            log.leftAt,
            log.returnedAt!,
            confirmedLog: log.reason.category == ReasonCategory.confirmed
                ? log
                : null,
          ),
      for (final span in breaks) _Gap(span.startedAt, span.endedAt),
    ]..sort((a, b) => a.start.compareTo(b.start));

    final confirmed = <DistractionLog>[];
    final stretches = <Duration>[];
    var stretchStart = startedAt;
    var notCounted = Duration.zero;

    for (final gap in gaps) {
      final log = gap.confirmedLog;
      if (log == null) {
        notCounted += gap.end.difference(gap.start);
        continue;
      }
      confirmed.add(log);
      stretches.add(_span(stretchStart, gap.start, notCounted));
      stretchStart = gap.end;
      notCounted = Duration.zero;
    }
    stretches.add(_span(stretchStart, endedAt, notCounted));

    final awayTotal = confirmed.fold(
      Duration.zero,
      (sum, log) => sum + (log.duration ?? Duration.zero),
    );
    final counts = <DistractionReason, int>{};
    for (final log in confirmed) {
      counts.update(log.reason, (count) => count + 1, ifAbsent: () => 1);
    }
    final shares = [
      for (final entry in counts.entries)
        ReasonShare(
          reason: entry.key,
          count: entry.value,
          share: entry.value / confirmed.length,
        ),
    ]..sort((a, b) => b.count.compareTo(a.count));

    // stretches[0] 은 첫 이탈 전, 마지막은 세션 종료로 끊긴 구간이다.
    // 그 사이 구간들이 "이탈에서 돌아와 다음 이탈까지" 이어진 구간이다.
    final afterReturn = stretches.length > 2
        ? stretches.sublist(1, stretches.length - 1)
        : const <Duration>[];

    // 확정 이탈 i 번 뒤의 집중 구간이 stretches[i + 1] 이다. 마지막 이탈 뒤(세션 종료로 끊김)는 뺀다.
    final byLog = <DistractionLog, Duration>{
      for (var i = 0; i < confirmed.length - 1; i++)
        confirmed[i]: stretches[i + 1],
    };

    return SessionSummary._(
      afterReturnByLog: byLog,
      confirmedCount: confirmed.length,
      averageAway: confirmed.isEmpty ? null : awayTotal ~/ confirmed.length,
      longestStretch: stretches.reduce((a, b) => a >= b ? a : b),
      afterReturnAverage: afterReturn.isEmpty
          ? null
          : afterReturn.fold(Duration.zero, (sum, d) => sum + d) ~/
                afterReturn.length,
      lastStretch: confirmed.isEmpty ? null : stretches.last,
      reasonShares: shares,
    );
  }

  static Duration _span(DateTime from, DateTime to, Duration notCounted) {
    final span = to.difference(from) - notCounted;
    return span.isNegative ? Duration.zero : span;
  }

  final int confirmedCount;

  /// 확정 이탈이 없으면 null.
  final Duration? averageAway;
  final Duration longestStretch;

  /// 이탈에서 돌아와 다음 이탈까지 이어진 집중 구간의 평균.
  /// 세션 종료로 끊긴 마지막 구간은 빼며, 해당 구간이 없으면 null.
  final Duration? afterReturnAverage;

  /// 마지막 이탈에서 돌아온 뒤 세션이 끝날 때까지의 집중 시간.
  /// 확정 이탈이 없으면 null.
  final Duration? lastStretch;

  /// 건수가 많은 순서.
  final List<ReasonShare> reasonShares;

  /// 확정 이탈 한 건마다, 그 이탈에서 돌아와 다음 확정 이탈까지 이어진 집중 구간.
  /// 마지막 확정 이탈은 세션 종료로 끊겨서 들어 있지 않다. 키는 [SessionSummary.from] 에 넘긴 기록 객체 그대로다.
  final Map<DistractionLog, Duration> afterReturnByLog;
}
