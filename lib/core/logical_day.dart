/// 새벽 4시를 하루의 마감 기준으로 보는 논리적 날짜.
/// 예: 11/2 03:59 는 11/1 로, 11/2 04:00 은 11/2 로 계산한다.
const int logicalDayStartHour = 4;

DateTime logicalDate(DateTime time, {int startHour = logicalDayStartHour}) {
  final shifted = time.subtract(Duration(hours: startHour));
  return DateTime(shifted.year, shifted.month, shifted.day);
}
