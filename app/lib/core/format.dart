import 'package:intl/intl.dart';

final _time = DateFormat('HH:mm');
final _number = NumberFormat('#,###');

String formatTime(DateTime at) => _time.format(at.toLocal());

String formatNumber(int value) => _number.format(value);
