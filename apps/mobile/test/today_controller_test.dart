import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/auth/session_store.dart';
import 'package:hepet/core/providers.dart';
import 'package:hepet/features/today/data/today_models.dart';
import 'package:hepet/features/today/data/today_repository.dart';
import 'package:hepet/features/today/today_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionStore extends Mock implements SessionStore {}

class _MockTodayRepository extends Mock implements TodayRepository {}

void main() {
  test(
    'correction can finish while a refresh has put state in loading',
    () async {
      final sessionStore = _MockSessionStore();
      final repository = _MockTodayRepository();
      final refreshResult = Completer<TodayData>();
      final correctionResult = Completer<CorrectionResult>();
      final task = TodayTask(
        id: 'task-1',
        version: 7,
        name: '晚间用药',
        taskType: 'MEDICATION',
        riskLevel: 'HIGH',
        status: 'COMPLETED',
        displayStatus: 'COMPLETED',
        scheduledStartAt: DateTime.utc(2026, 8, 5, 12),
        scheduledEndAt: DateTime.utc(2026, 8, 5, 13),
        pet: const TaskPetSummary(id: 'pet-1', name: '团子'),
        latestRecord: LatestRecordSummary(
          id: 'record-1',
          type: 'COMPLETION',
          performedAt: DateTime.utc(2026, 8, 5, 12, 5),
          actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
        ),
        primaryRecord: LatestRecordSummary(
          id: 'record-1',
          type: 'COMPLETION',
          performedAt: DateTime.utc(2026, 8, 5, 12, 5),
          actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
        ),
      );
      final data = TodayData(
        householdId: 'household-1',
        date: '2026-08-05',
        timezone: 'Asia/Shanghai',
        generatedAt: DateTime.utc(2026, 8, 5, 12),
        pets: const [],
        progress: const TodayProgress(completed: 1, total: 1, ratio: 1),
        urgentTasks: const [],
        tasks: [task],
      );
      var loadCount = 0;

      when(() => sessionStore.read()).thenAnswer(
        (_) async => const Session(
          userId: 'user-1',
          deviceId: 'device-1',
          accessToken: 'access-token',
          refreshToken: 'refresh-token',
          householdId: 'household-1',
        ),
      );
      when(
        () => repository.load('household-1', petId: any(named: 'petId')),
      ).thenAnswer((_) {
        loadCount += 1;
        return loadCount == 1 ? Future.value(data) : refreshResult.future;
      });
      when(
        () => repository.correctCompletionTime(
          'household-1',
          task,
          performedAt: any(named: 'performedAt'),
        ),
      ).thenAnswer((_) => correctionResult.future);

      final container = ProviderContainer(
        overrides: [
          sessionStoreProvider.overrideWithValue(sessionStore),
          todayRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      await container.read(todayControllerProvider.future);
      final controller = container.read(todayControllerProvider.notifier);

      final correction = controller.correctCompletionTime(
        task,
        performedAt: DateTime.utc(2026, 8, 5, 12, 20),
      );
      final refresh = controller.refresh();
      expect(
        container.read(todayControllerProvider),
        isA<AsyncLoading<TodayData>>(),
      );

      correctionResult.complete(
        CorrectionResult(
          requestId: 'request-1',
          taskVersion: 8,
          latestRecord: LatestRecordSummary(
            id: 'record-2',
            type: 'CORRECTION',
            performedAt: DateTime.utc(2026, 8, 5, 12, 20),
            actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
          ),
        ),
      );
      await expectLater(correction, completes);
      expect(
        container
            .read(todayControllerProvider)
            .requireValue
            .tasks
            .single
            .version,
        8,
      );

      refreshResult.complete(data);
      await refresh;
      final finalTask = container
          .read(todayControllerProvider)
          .requireValue
          .tasks
          .single;
      expect(finalTask.version, 8);
      expect(finalTask.primaryRecord?.id, 'record-2');
    },
  );

  test('a correction result does not cancel a newer pet selection', () async {
    final sessionStore = _MockSessionStore();
    final repository = _MockTodayRepository();
    final filteredResult = Completer<TodayData>();
    final correctionResult = Completer<CorrectionResult>();
    final originalTask = TodayTask(
      id: 'task-1',
      version: 7,
      name: '晚间用药',
      taskType: 'MEDICATION',
      riskLevel: 'HIGH',
      status: 'COMPLETED',
      displayStatus: 'COMPLETED',
      scheduledStartAt: DateTime.utc(2026, 8, 5, 12),
      scheduledEndAt: DateTime.utc(2026, 8, 5, 13),
      pet: const TaskPetSummary(id: 'pet-1', name: '团子'),
      latestRecord: LatestRecordSummary(
        id: 'record-1',
        type: 'COMPLETION',
        performedAt: DateTime.utc(2026, 8, 5, 12, 5),
        actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
      ),
      primaryRecord: LatestRecordSummary(
        id: 'record-1',
        type: 'COMPLETION',
        performedAt: DateTime.utc(2026, 8, 5, 12, 5),
        actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
      ),
    );
    final initialData = TodayData(
      householdId: 'household-1',
      date: '2026-08-05',
      timezone: 'Asia/Shanghai',
      generatedAt: DateTime.utc(2026, 8, 5, 12),
      pets: const [],
      progress: const TodayProgress(completed: 1, total: 1, ratio: 1),
      urgentTasks: const [],
      tasks: [originalTask],
    );
    final selectedTask = TodayTask(
      id: 'task-2',
      version: 3,
      name: '晚餐',
      taskType: 'FEEDING',
      riskLevel: 'LOW',
      status: 'ACTIVE',
      displayStatus: 'ACTIVE',
      scheduledStartAt: DateTime.utc(2026, 8, 5, 13),
      scheduledEndAt: DateTime.utc(2026, 8, 5, 14),
      pet: const TaskPetSummary(id: 'pet-2', name: '可乐'),
    );
    final selectedData = TodayData(
      householdId: 'household-1',
      date: '2026-08-05',
      timezone: 'Asia/Shanghai',
      generatedAt: DateTime.utc(2026, 8, 5, 12, 1),
      pets: const [],
      selectedPetId: 'pet-2',
      progress: const TodayProgress(completed: 0, total: 1, ratio: 0),
      urgentTasks: [selectedTask],
      tasks: [selectedTask],
    );
    var loadCount = 0;

    when(() => sessionStore.read()).thenAnswer(
      (_) async => const Session(
        userId: 'user-1',
        deviceId: 'device-1',
        accessToken: 'access-token',
        refreshToken: 'refresh-token',
        householdId: 'household-1',
      ),
    );
    when(
      () => repository.load('household-1', petId: any(named: 'petId')),
    ).thenAnswer((_) {
      loadCount += 1;
      return loadCount == 1 ? Future.value(initialData) : filteredResult.future;
    });
    when(
      () => repository.correctCompletionTime(
        'household-1',
        originalTask,
        performedAt: any(named: 'performedAt'),
      ),
    ).thenAnswer((_) => correctionResult.future);

    final container = ProviderContainer(
      overrides: [
        sessionStoreProvider.overrideWithValue(sessionStore),
        todayRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    await container.read(todayControllerProvider.future);
    final controller = container.read(todayControllerProvider.notifier);

    final correction = controller.correctCompletionTime(
      originalTask,
      performedAt: DateTime.utc(2026, 8, 5, 12, 20),
    );
    final selection = controller.selectPet('pet-2');
    correctionResult.complete(
      CorrectionResult(
        requestId: 'request-1',
        taskVersion: 8,
        latestRecord: LatestRecordSummary(
          id: 'record-2',
          type: 'CORRECTION',
          performedAt: DateTime.utc(2026, 8, 5, 12, 20),
          actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
        ),
      ),
    );
    await correction;
    expect(
      container.read(todayControllerProvider),
      isA<AsyncLoading<TodayData>>(),
    );

    filteredResult.complete(selectedData);
    await selection;
    final finalData = container.read(todayControllerProvider).requireValue;
    expect(finalData.selectedPetId, 'pet-2');
    expect(finalData.tasks.single.id, 'task-2');
  });

  test('a delayed correction response cannot downgrade a newer task', () async {
    final sessionStore = _MockSessionStore();
    final repository = _MockTodayRepository();
    final correctionResult = Completer<CorrectionResult>();
    final originalRecord = LatestRecordSummary(
      id: 'record-1',
      type: 'COMPLETION',
      performedAt: DateTime.utc(2026, 8, 5, 12, 5),
      actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
    );
    final originalTask = TodayTask(
      id: 'task-1',
      version: 7,
      name: '晚间用药',
      taskType: 'MEDICATION',
      riskLevel: 'HIGH',
      status: 'COMPLETED',
      displayStatus: 'COMPLETED',
      scheduledStartAt: DateTime.utc(2026, 8, 5, 12),
      scheduledEndAt: DateTime.utc(2026, 8, 5, 13),
      pet: const TaskPetSummary(id: 'pet-1', name: '团子'),
      latestRecord: originalRecord,
      primaryRecord: originalRecord,
    );
    final newerRecord = LatestRecordSummary(
      id: 'record-3',
      type: 'CORRECTION',
      performedAt: DateTime.utc(2026, 8, 5, 12, 30),
      actor: const PersonSummary(id: 'user-2', nickname: '爸爸'),
    );
    TodayData dataFor(TodayTask task) => TodayData(
      householdId: 'household-1',
      date: '2026-08-05',
      timezone: 'Asia/Shanghai',
      generatedAt: DateTime.utc(2026, 8, 5, 12),
      pets: const [],
      progress: const TodayProgress(completed: 1, total: 1, ratio: 1),
      urgentTasks: const [],
      tasks: [task],
    );
    final newerTask = originalTask.copyWith(
      version: 9,
      latestRecord: newerRecord,
      primaryRecord: newerRecord,
    );
    var loadCount = 0;

    when(() => sessionStore.read()).thenAnswer(
      (_) async => const Session(
        userId: 'user-1',
        deviceId: 'device-1',
        accessToken: 'access-token',
        refreshToken: 'refresh-token',
        householdId: 'household-1',
      ),
    );
    when(
      () => repository.load('household-1', petId: any(named: 'petId')),
    ).thenAnswer((_) async {
      loadCount += 1;
      return dataFor(loadCount == 1 ? originalTask : newerTask);
    });
    when(
      () => repository.correctCompletionTime(
        'household-1',
        originalTask,
        performedAt: any(named: 'performedAt'),
      ),
    ).thenAnswer((_) => correctionResult.future);

    final container = ProviderContainer(
      overrides: [
        sessionStoreProvider.overrideWithValue(sessionStore),
        todayRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    await container.read(todayControllerProvider.future);
    final controller = container.read(todayControllerProvider.notifier);

    final correction = controller.correctCompletionTime(
      originalTask,
      performedAt: DateTime.utc(2026, 8, 5, 12, 20),
    );
    await controller.refresh();
    expect(
      container.read(todayControllerProvider).requireValue.tasks.single.version,
      9,
    );
    correctionResult.complete(
      CorrectionResult(
        requestId: 'request-1',
        taskVersion: 8,
        latestRecord: LatestRecordSummary(
          id: 'record-2',
          type: 'CORRECTION',
          performedAt: DateTime.utc(2026, 8, 5, 12, 20),
          actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
        ),
      ),
    );
    await correction;

    final finalTask = container
        .read(todayControllerProvider)
        .requireValue
        .tasks
        .single;
    expect(finalTask.version, 9);
    expect(finalTask.primaryRecord?.id, 'record-3');
  });
}
