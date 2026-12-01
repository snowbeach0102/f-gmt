/// 이탈이 길어질 때 앱이 얼마나 적극적으로 알려 줄지.
enum NudgeLevel {
  /// 아무것도 하지 않는다. 공부 중 알림도 띄우지 않는다.
  off('off', '끄기'),

  /// 이탈이 3분·10분 길어지면 질문 알림을 보낸다.
  notify('notify', '알림만'),

  /// 이탈이 3분 길어지면 앱을 앞으로 끌어와 "이번에 할 일"을 따라 쓰게 한다(복귀 미션).
  /// 10분이 되도록 돌아오지 않으면 질문 알림도 보낸다.
  /// '다른 앱 위에 표시' 권한이 없거나 이번에 할 일이 비어 있으면 알림만 보낸다.
  notifyMission('mission', '알림+미션');

  const NudgeLevel(this.code, this.label);

  final String code;
  final String label;

  /// 처음 쓰는 사람과, 모르는 값(옛 버전·깨진 값)이 저장된 사람의 기본값.
  static const NudgeLevel defaultLevel = NudgeLevel.notify;

  static NudgeLevel fromCode(String? code) => values.firstWhere(
    (level) => level.code == code,
    orElse: () => defaultLevel,
  );
}
