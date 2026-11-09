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

/// 세션 종료 후 보여 주는 회복 중심 요약.
///
/// 집중 구간은 확정 이탈로만 끊는다. 확정이 아닌 이탈(제외·미확정)은 구간을
/// 끊지 않고 그 시간만 뺀다. 세션 종료로 끊긴 마지막 구간도 가장 긴 구간
/// 후보에는 포함한다.
class SessionSummary {
  const SessionSummary._({
    required this.confirmedCount,
    required this.averageAway,
    required this.longestStretch,
    required this.reasonShares,
  });

  factory SessionSummary.from({
    required DateTime startedAt,
    required DateTime endedAt,
    required List<DistractionLog> logs,
  }) {
    final confirmed = <DistractionLog>[];
    final stretches = <Duration>[];
    var stretchStart = startedAt;
    var notCounted = Duration.zero;

    for (final log in logs) {
      final returnedAt = log.returnedAt;
      if (returnedAt == null) continue;
      if (log.reason.category == ReasonCategory.confirmed) {
        confirmed.add(log);
        stretches.add(_span(stretchStart, log.leftAt, notCounted));
        stretchStart = returnedAt;
        notCounted = Duration.zero;
      } else {
        notCounted += returnedAt.difference(log.leftAt);
      }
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

    return SessionSummary._(
      confirmedCount: confirmed.length,
      averageAway: confirmed.isEmpty ? null : awayTotal ~/ confirmed.length,
      longestStretch: stretches.reduce((a, b) => a >= b ? a : b),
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

  /// 건수가 많은 순서.
  final List<ReasonShare> reasonShares;
}
