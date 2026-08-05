import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/api/api_client.dart';
import 'package:hepet/features/household/data/household_repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockApiClient extends Mock implements ApiClient {}

class _MockDio extends Mock implements Dio {}

void main() {
  test('CarePlanDetail parses schedule, reminders and paused state', () {
    final plan = CarePlanDetail.fromJson({
      'id': 'plan-1',
      'petId': 'pet-1',
      'name': '早餐',
      'taskType': 'FEEDING',
      'scheduleRule': {
        'type': 'WEEKLY',
        'localTime': '08:30',
        'windowMinutes': 60,
        'weekdays': [1, 3, 5],
      },
      'reminderRule': {
        'upcomingMinutes': 10,
        'overdueMinutes': 30,
        'escalationMinutes': 60,
      },
      'pausedAt': '2026-08-05T08:00:00.000Z',
      'version': 4,
    });

    expect(plan.scheduleType, 'WEEKLY');
    expect(plan.localTime, '08:30');
    expect(plan.upcomingReminderMinutes, 10);
    expect(plan.escalationReminderMinutes, 60);
    expect(plan.paused, isTrue);
    expect(plan.version, 4);
  });

  test('updatePlan sends the current version with edited values', () async {
    final api = _MockApiClient();
    final dio = _MockDio();
    when(() => api.dio).thenReturn(dio);
    when(
      () => dio.patch<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer(
      (invocation) async => Response<Map<String, dynamic>>(
        data: const {},
        requestOptions: RequestOptions(
          path: invocation.positionalArguments.first as String,
        ),
      ),
    );
    const plan = CarePlanDetail(
      id: 'plan-1',
      petId: 'pet-1',
      name: '早餐',
      taskType: 'FEEDING',
      scheduleType: 'DAILY_FIXED',
      localTime: '08:00',
      windowMinutes: 60,
      upcomingReminderMinutes: 5,
      overdueReminderMinutes: 15,
      escalationReminderMinutes: 30,
      paused: false,
      version: 4,
    );

    await HouseholdRepository(api).updatePlan(
      'household-1',
      plan,
      name: '早饭',
      localTime: '08:30',
      paused: true,
    );

    final data =
        verify(
              () => dio.patch<Map<String, dynamic>>(
                '/households/household-1/care-plans/plan-1',
                data: captureAny(named: 'data'),
              ),
            ).captured.single
            as Map<String, dynamic>;
    expect(data, {
      'expectedVersion': 4,
      'name': '早饭',
      'localTime': '08:30',
      'paused': true,
    });
  });
}
