import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

String formatHouseholdTime(
  DateTime instant,
  String timezone, {
  String pattern = 'HH:mm',
}) {
  final location = tz.getLocation(timezone);
  return DateFormat(pattern).format(tz.TZDateTime.from(instant, location));
}

DateTime householdWallTimeToUtc({
  required DateTime date,
  required int hour,
  required int minute,
  required String timezone,
}) {
  final location = tz.getLocation(timezone);
  return tz.TZDateTime(
    location,
    date.year,
    date.month,
    date.day,
    hour,
    minute,
  ).toUtc();
}

bool isSameHouseholdMinute(DateTime left, DateTime right, String timezone) {
  final location = tz.getLocation(timezone);
  final localLeft = tz.TZDateTime.from(left, location);
  final localRight = tz.TZDateTime.from(right, location);
  return localLeft.year == localRight.year &&
      localLeft.month == localRight.month &&
      localLeft.day == localRight.day &&
      localLeft.hour == localRight.hour &&
      localLeft.minute == localRight.minute;
}
