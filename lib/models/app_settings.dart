import 'package:flutter/material.dart' show ThemeMode;

import 'nudge_level.dart';

/// 사용자가 설정 화면에서 바꾸는 값.
class AppSettings {
  const AppSettings({
    this.defaultGoalMinutes,
    this.maxBreakMinutes,
    this.pomodoroEnabled = false,
    this.pomodoroFocusMinutes = 25,
    this.pomodoroRestMinutes = 5,
    this.themeMode = ThemeMode.system,
    this.lastSubjectId,
    this.nudgeLevel = NudgeLevel.defaultLevel,
  });

  /// 앱을 열 때 미리 고르는 목표 시간(분). null 이면 목표 없음.
  final int? defaultGoalMinutes;

  /// 수동 휴식의 최대 시간(분). 넘으면 자동으로 끝낸다. null 이면 제한 없음.
  final int? maxBreakMinutes;

  /// 켜면 집중과 휴식이 자동으로 번갈아 시작된다.
  final bool pomodoroEnabled;
  final int pomodoroFocusMinutes;
  final int pomodoroRestMinutes;

  final ThemeMode themeMode;

  /// 마지막으로 쓴 과목. 다음에 앱을 열 때 미리 고른다.
  final String? lastSubjectId;

  /// 이탈이 길어질 때 알려 주는 정도.
  final NudgeLevel nudgeLevel;

  AppSettings copyWith({
    int? defaultGoalMinutes,
    bool clearDefaultGoal = false,
    int? maxBreakMinutes,
    bool clearMaxBreak = false,
    bool? pomodoroEnabled,
    int? pomodoroFocusMinutes,
    int? pomodoroRestMinutes,
    ThemeMode? themeMode,
    String? lastSubjectId,
    bool clearLastSubject = false,
    NudgeLevel? nudgeLevel,
  }) {
    return AppSettings(
      defaultGoalMinutes: clearDefaultGoal
          ? null
          : (defaultGoalMinutes ?? this.defaultGoalMinutes),
      maxBreakMinutes: clearMaxBreak
          ? null
          : (maxBreakMinutes ?? this.maxBreakMinutes),
      pomodoroEnabled: pomodoroEnabled ?? this.pomodoroEnabled,
      pomodoroFocusMinutes: pomodoroFocusMinutes ?? this.pomodoroFocusMinutes,
      pomodoroRestMinutes: pomodoroRestMinutes ?? this.pomodoroRestMinutes,
      themeMode: themeMode ?? this.themeMode,
      lastSubjectId: clearLastSubject
          ? null
          : (lastSubjectId ?? this.lastSubjectId),
      nudgeLevel: nudgeLevel ?? this.nudgeLevel,
    );
  }

  Map<String, dynamic> toJson() => {
    'defaultGoalMinutes': defaultGoalMinutes,
    'maxBreakMinutes': maxBreakMinutes,
    'pomodoroEnabled': pomodoroEnabled,
    'pomodoroFocusMinutes': pomodoroFocusMinutes,
    'pomodoroRestMinutes': pomodoroRestMinutes,
    'themeMode': themeMode.name,
    'lastSubjectId': lastSubjectId,
    'nudgeLevel': nudgeLevel.code,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      defaultGoalMinutes: (json['defaultGoalMinutes'] as num?)?.toInt(),
      maxBreakMinutes: (json['maxBreakMinutes'] as num?)?.toInt(),
      pomodoroEnabled: json['pomodoroEnabled'] as bool? ?? false,
      pomodoroFocusMinutes:
          (json['pomodoroFocusMinutes'] as num?)?.toInt() ?? 25,
      pomodoroRestMinutes: (json['pomodoroRestMinutes'] as num?)?.toInt() ?? 5,
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == json['themeMode'],
        orElse: () => ThemeMode.system,
      ),
      lastSubjectId: json['lastSubjectId'] as String?,
      nudgeLevel: NudgeLevel.fromCode(json['nudgeLevel'] as String?),
    );
  }
}
