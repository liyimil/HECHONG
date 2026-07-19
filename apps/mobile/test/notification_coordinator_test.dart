import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/api/api_client.dart';
import 'package:hepet/core/auth/session_store.dart';
import 'package:hepet/core/notifications/notification_coordinator.dart';
import 'package:mocktail/mocktail.dart';

class _MockApiClient extends Mock implements ApiClient {}

class _MockDio extends Mock implements Dio {}

class _MockSessionStore extends Mock implements SessionStore {}

void main() {
  late _MockApiClient api;
  late _MockDio dio;
  late List<String> outcomes;
  late NotificationCoordinator coordinator;

  setUp(() {
    api = _MockApiClient();
    dio = _MockDio();
    outcomes = [];
    when(() => api.dio).thenReturn(dio);
    coordinator = NotificationCoordinator(
      api: api,
      sessions: _MockSessionStore(),
      onOpenTask: (_) {},
      onPermissionResult: (_) {},
      onActionCompleted: outcomes.add,
    );
  });

  test('高风险通知快捷完成只进入确认流程，不直接写完成记录', () async {
    final result = await coordinator.performAction(
      action: 'complete',
      householdId: 'household-1',
      notificationId: 'notification-1',
      taskId: 'task-1',
      taskVersion: 2,
      requiresConfirmation: true,
      navigate: false,
    );

    expect(result.outcome, NotificationActionOutcome.confirmationRequired);
    verifyNever(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    );
  });

  test('普通任务快捷完成携带服务端版本和通知来源', () async {
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer(
      (invocation) async => Response<Map<String, dynamic>>(
        data: const {},
        requestOptions: RequestOptions(
          path: invocation.positionalArguments.first as String,
        ),
      ),
    );

    final result = await coordinator.performAction(
      action: 'complete',
      householdId: 'household-1',
      notificationId: 'notification-1',
      taskId: 'task-1',
      taskVersion: 7,
      requiresConfirmation: false,
      navigate: false,
    );

    expect(result.outcome, NotificationActionOutcome.completed);
    expect(outcomes, ['SUCCESS']);
    final captured =
        verify(
              () => dio.post<Map<String, dynamic>>(
                '/households/household-1/care-tasks/task-1/complete',
                data: captureAny(named: 'data'),
              ),
            ).captured.single
            as Map<String, dynamic>;
    expect(captured['expectedVersion'], 7);
    expect(captured['source'], 'NOTIFICATION');
  });

  test('稍后提醒创建十分钟后的去重通知', () async {
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        data: const {},
        requestOptions: RequestOptions(path: '/notifications/snooze'),
      ),
    );

    final result = await coordinator.performAction(
      action: 'snooze',
      householdId: 'household-1',
      notificationId: 'notification-1',
      taskId: 'task-1',
      taskVersion: 1,
      requiresConfirmation: false,
      navigate: false,
    );

    expect(result.outcome, NotificationActionOutcome.snoozed);
    final captured =
        verify(
              () => dio.post<Map<String, dynamic>>(
                '/notifications/notification-1/snooze',
                data: captureAny(named: 'data'),
              ),
            ).captured.single
            as Map<String, dynamic>;
    expect(captured['minutes'], 10);
  });
}
