import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/time/household_time.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  setUpAll(tz.initializeTimeZones);

  test('家庭墙上时间按IANA时区转换为UTC', () {
    final result = householdWallTimeToUtc(
      date: DateTime(2026, 8, 6),
      hour: 8,
      minute: 30,
      timezone: 'Asia/Shanghai',
    );

    expect(result, DateTime.utc(2026, 8, 6, 0, 30));
  });

  test('同一分钟比较忽略秒但保留家庭日期边界', () {
    expect(
      isSameHouseholdMinute(
        DateTime.utc(2026, 8, 5, 16, 0, 1),
        DateTime.utc(2026, 8, 5, 16, 0, 59),
        'Asia/Shanghai',
      ),
      isTrue,
    );
    expect(
      isSameHouseholdMinute(
        DateTime.utc(2026, 8, 5, 15, 59, 59),
        DateTime.utc(2026, 8, 5, 16, 0),
        'Asia/Shanghai',
      ),
      isFalse,
    );
  });
}
