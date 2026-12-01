import '../models/distraction_reason.dart';
import 'session_summary.dart';

/// 세션 요약 아래에 보여 주는 다음 행동 제안.
///
/// 규칙 기반이다. 이번 세션 기록만 보고 제안하며 효과를 약속하지 않는다.
class CoachingTip {
  const CoachingTip({required this.message, this.extra, this.isPraise = false});

  final String message;

  /// 덧붙이는 한 줄. 없을 수 있다.
  final String? extra;

  /// 이탈이 없어 처방 대신 칭찬을 보여 주는 경우.
  final bool isPraise;
}

/// 이 길이 이상 이탈 없이 이어져야 칭찬한다. 너무 짧은 세션은 칭찬도 하지 않는다.
const Duration praiseMinStretch = Duration(minutes: 5);

/// 한 번 나가면 이 시간 이상 걸릴 때 계획 휴식을 권한다.
const Duration longAwayThreshold = Duration(minutes: 5);

const _reasonTips = {
  DistractionReason.shortForm:
      '숏폼·SNS 이탈이 가장 많았어요. 다음엔 폰을 손이 닿지 않는 곳에 두고 시작해 볼까요?',
  DistractionReason.messenger: '메신저·알림 확인이 가장 많았어요. 시작하기 전에 알림을 잠깐 꺼 두면 어떨까요?',
  DistractionReason.stuck:
      '막혀서 폰을 본 경우가 가장 많았어요. 막히면 질문만 메모해 두고 다음 문제로 넘어가 보세요.',
  DistractionReason.otherDistraction:
      '기타 이유가 가장 많았어요. 어떤 때 손이 가는지 사유를 더 구체적으로 골라 두면 다음에 도움이 돼요.',
};

const _praise = '이탈 없이 이어서 집중했어요. 지금 방식이 잘 맞는 것 같아요.';

const _longAwayExtra =
    '한 번 나가면 돌아오는 데 시간이 걸리는 편이에요. 쉬고 싶을 땐 나가기 전에 휴식 버튼을 눌러 보세요.';

/// 요약에서 제안 한 가지를 고른다. 보여 줄 게 없으면 null.
CoachingTip? coachingFor(SessionSummary summary) {
  if (summary.confirmedCount == 0) {
    if (summary.longestStretch < praiseMinStretch) return null;
    return const CoachingTip(message: _praise, isPraise: true);
  }

  final message = _reasonTips[summary.reasonShares.first.reason];
  if (message == null) return null;

  final average = summary.averageAway;
  return CoachingTip(
    message: message,
    extra: average != null && average >= longAwayThreshold
        ? _longAwayExtra
        : null,
  );
}
