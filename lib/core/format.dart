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

/// 기록 목록의 시각 표시용 `HH:MM:SS`.
String formatTimeOfDay(DateTime time) {
  return '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}';
}
