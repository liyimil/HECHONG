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
