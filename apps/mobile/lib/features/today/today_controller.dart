import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/providers.dart';
import 'data/today_models.dart';
import 'data/today_repository.dart';

final todayRepositoryProvider = Provider<TodayRepository>(
  (ref) => TodayRepository(
    ref.watch(apiClientProvider),
    ref.watch(databaseProvider),
  ),
);
final todayControllerProvider =
    AsyncNotifierProvider<TodayController, TodayData>(TodayController.new);

class TodayController extends AsyncNotifier<TodayData> {
  String? _petId;

  @override
  Future<TodayData> build() async {
    final session = await ref.watch(sessionProvider.future);
    final householdId = session?.householdId;
    if (householdId == null) throw StateError('尚未选择家庭');
    return ref.read(todayRepositoryProvider).load(householdId, petId: _petId);
  }

  Future<void> refresh() async {
    state = const AsyncLoading<TodayData>();
    state = await AsyncValue.guard(build);
  }

  Future<void> selectPet(String? petId) async {
    _petId = petId;
    await refresh();
  }

  Future<CompletionResult> complete(TodayTask task) async {
    final current = state.requireValue;
    final householdId = current.householdId;
    final optimistic = task.copyWith(
      status: 'COMPLETED',
      displayStatus: 'COMPLETED',
      pendingSync: true,
    );
    _replaceTask(optimistic);
    try {
      final result = await ref
          .read(todayRepositoryProvider)
          .complete(householdId, task);
      _replaceTask(
        optimistic.copyWith(
          version: result.taskVersion,
          pendingSync: result.queued,
        ),
      );
      unawaited(
        ref
            .read(analyticsProvider)
            .record(
              'CARE_TASK_COMPLETED',
              householdId: householdId,
              properties: {
                'taskType': task.taskType,
                'source': result.queued ? 'OFFLINE' : 'APP',
              },
            ),
      );
      return result;
    } on ApiException catch (error) {
      _replaceTask(task);
      if (error.code == 'TASK_ALREADY_COMPLETED') {
        unawaited(
          ref
              .read(analyticsProvider)
              .record(
                'DUPLICATE_ACTION_BLOCKED',
                householdId: householdId,
                properties: {'taskType': task.taskType, 'outcome': 'BLOCKED'},
              ),
        );
      }
      rethrow;
    } catch (_) {
      _replaceTask(task);
      rethrow;
    }
  }

  Future<void> recordExtraExecution(
    TodayTask task, {
    required String reasonCode,
  }) async {
    final householdId = state.requireValue.householdId;
    await ref
        .read(todayRepositoryProvider)
        .recordExtraExecution(householdId, task, reasonCode: reasonCode);
    await refresh();
  }

  Future<void> skip(TodayTask task, {required String reasonCode}) async {
    final householdId = state.requireValue.householdId;
    await ref
        .read(todayRepositoryProvider)
        .skip(householdId, task, reasonCode: reasonCode);
    unawaited(
      ref
          .read(analyticsProvider)
          .record(
            'CARE_TASK_SKIPPED',
            householdId: householdId,
            properties: {'taskType': task.taskType, 'source': 'APP'},
          ),
    );
    await refresh();
  }

  Future<Map<String, dynamic>> audit(TodayTask task) {
    final householdId = state.requireValue.householdId;
    return ref.read(todayRepositoryProvider).audit(householdId, task.id);
  }

  Future<void> revokeCompletion(TodayTask task) async {
    final householdId = state.requireValue.householdId;
    await ref.read(todayRepositoryProvider).revokeCompletion(householdId, task);
    await refresh();
  }

  Future<void> undo(TodayTask original, CompletionResult completion) async {
    final householdId = state.requireValue.householdId;
    await ref
        .read(todayRepositoryProvider)
        .undo(householdId, original, completion);
    _replaceTask(original.copyWith(pendingSync: false));
  }

  Future<void> dismissConflict(OfflineConflict conflict) async {
    await ref.read(todayRepositoryProvider).dismissConflict(conflict.requestId);
    final current = state.requireValue;
    state = AsyncData(
      current.copyWith(
        offlineConflicts: current.offlineConflicts
            .where((item) => item.requestId != conflict.requestId)
            .toList(),
      ),
    );
  }

  void _replaceTask(TodayTask replacement) {
    final current = state.requireValue;
    final tasks = current.tasks
        .map((task) => task.id == replacement.id ? replacement : task)
        .toList();
    final completed = tasks.where((task) => task.status == 'COMPLETED').length;
    state = AsyncData(
      current.copyWith(
        tasks: tasks,
        urgentTasks: tasks
            .where((task) => ['ACTIVE', 'OVERDUE'].contains(task.displayStatus))
            .toList(),
        progress: TodayProgress(
          completed: completed,
          total: tasks.length,
          ratio: tasks.isEmpty ? 0 : completed / tasks.length,
        ),
      ),
    );
  }
}
