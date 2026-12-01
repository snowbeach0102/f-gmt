/// 이탈 사유가 통계에서 어떻게 처리되는지.
enum ReasonCategory {
  /// 이탈률에 포함되는 확정 이탈.
  confirmed,

  /// 이탈률에서 제외하고 별도 집계.
  excluded,

  /// 사유를 고르지 않아 판단 보류.
  undecided,
}

/// 이탈 사유. 문구와 분류는 사용자 확인 후 바꿀 수 있도록 이 목록 한 곳에서만 관리한다.
enum DistractionReason {
  shortForm('shortform', '숏폼·SNS', ReasonCategory.confirmed),
  messenger('messenger', '메신저·알림 확인', ReasonCategory.confirmed),
  stuck('stuck', '막혀서 딴짓', ReasonCategory.confirmed),
  otherDistraction('other', '기타 딴짓', ReasonCategory.confirmed),
  studyApp('study_app', '공부 관련 앱 사용', ReasonCategory.excluded),
  screenOffOrCall('screen_off_call', '화면 꺼짐·전화', ReasonCategory.excluded),
  unselected('unselected', '미선택', ReasonCategory.undecided);

  const DistractionReason(this.code, this.label, this.category);

  final String code;
  final String label;
  final ReasonCategory category;

  /// 저장된 코드를 사유로 되돌린다. 모르는 코드(옛 버전 등)는 미선택으로 본다.
  static DistractionReason fromCode(String? code) {
    return values.firstWhere(
      (reason) => reason.code == code,
      orElse: () => unselected,
    );
  }

  /// 사유 선택 화면에 보여 줄 목록 (미선택 제외).
  static List<DistractionReason> get choices =>
      values.where((reason) => reason != unselected).toList();
}
