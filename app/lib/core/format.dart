import 'package:intl/intl.dart';

final _time = DateFormat('HH:mm');
final _number = NumberFormat('#,###');

String formatTime(DateTime at) => _time.format(at.toLocal());

String formatNumber(int value) => _number.format(value);

/// 화면에 보이는 HH:MM끼리 뺀 분. 15:18:50 → 15:20:10은 2분. 표시용.
int minutesBetween(DateTime from, DateTime to) {
  DateTime floor(DateTime t) =>
      DateTime(t.year, t.month, t.day, t.hour, t.minute);
  return floor(to.toLocal()).difference(floor(from.toLocal())).inMinutes;
}

/// 근무 구분 이름. day → 주간, night → 야간.
String shiftTypeLabel(String shiftType) => shiftType == 'day' ? '주간' : '야간';

/// 분을 화면 글자로. 1시간 미만이면 "45분", 아니면 반올림한 "19시간".
String formatDuration(int minutes) =>
    minutes < 60 ? '$minutes분' : '${formatNumber((minutes / 60).round())}시간';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// "11/13 (금)".
String formatMonthDay(DateTime date) =>
    '${date.month}/${date.day} (${_weekdays[date.weekday - 1]})';
