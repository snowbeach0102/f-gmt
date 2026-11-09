String _two(int value) => value.toString().padLeft(2, '0');

/// 타이머 표시용 `HH:MM:SS`.
String formatClock(Duration duration) {
  return '${_two(duration.inHours)}:'
      '${_two(duration.inMinutes.remainder(60))}:'
      '${_two(duration.inSeconds.remainder(60))}';
}

/// 이탈 시간 표시용. 1분 미만은 `30초`, 이상은 `2분 5초`.
String formatAway(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60);
  return minutes == 0 ? '$seconds초' : '$minutes분 $seconds초';
}

/// 집중 구간처럼 긴 시간 표시용. 1시간 이상은 `1시간 5분`, 미만은 [formatAway].
String formatSpan(Duration duration) {
  if (duration.inHours == 0) return formatAway(duration);
  return '${duration.inHours}시간 ${duration.inMinutes.remainder(60)}분';
}

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// 날짜 머리글용 `11월 9일 (월)`.
String formatDay(DateTime day) =>
    '${day.month}월 ${day.day}일 (${_weekdays[day.weekday - 1]})';

/// 짧은 날짜 `11/9`. 막대 그래프 아래 글자처럼 좁은 곳에 쓴다.
String formatShortDay(DateTime day) => '${day.month}/${day.day}';

/// 요일 한 글자.
String formatWeekday(DateTime day) => _weekdays[day.weekday - 1];

/// 시계 표시용 `HH:MM`.
String formatHm(DateTime time) => '${_two(time.hour)}:${_two(time.minute)}';

/// 누적 시간 표시용. 1분 미만은 `0분`, 1시간 미만은 `35분`, 이상은 `1시간 5분`.
String formatTotal(Duration duration) {
  if (duration.inHours == 0) return '${duration.inMinutes}분';
  return '${duration.inHours}시간 ${duration.inMinutes.remainder(60)}분';
}

/// 기록 목록의 시각 표시용 `HH:MM:SS`.
String formatTimeOfDay(DateTime time) {
  return '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}';
}
