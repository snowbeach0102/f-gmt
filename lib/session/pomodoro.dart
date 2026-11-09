/// 포모도로 한 바퀴: 집중 [focus] 뒤에 휴식 [rest]. 세션 안에서 자동으로 반복된다.
class PomodoroPlan {
  const PomodoroPlan({required this.focus, required this.rest});

  final Duration focus;
  final Duration rest;
}

/// 시간이 흐르며 세션이 스스로 바꾼 일. 화면이 안내 문구를 띄울 때 쓴다.
enum SessionTick {
  none,

  /// 집중 시간을 채워 자동으로 휴식을 시작했다.
  pomodoroBreakStarted,

  /// 휴식 시간을 채워 자동으로 집중을 이어 갔다.
  pomodoroBreakEnded,

  /// 수동 휴식이 최대 시간을 넘어 자동으로 끝났다.
  breakLimitReached,
}
