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
  TodayData? _lastData;
  int _refreshGeneration = 0;

  @override
  Future<TodayData> build() async {
    final session = await ref.watch(sessionProvider.future);
    final householdId = session?.householdId;
    if (householdId == null) throw StateError('尚未选择家庭');
    final data = await ref
        .read(todayRepositoryProvider)
        .load(householdId, petId: _petId);
    _lastData = data;
    return data;
  }

  Future<void> refresh() async {
    final generation = ++_refreshGeneration;
    state = const AsyncLoading<TodayData>();
    final session = await ref.read(sessionProvider.future);
    final householdId = session?.householdId;
    final result = householdId == null
        ? AsyncError<TodayData>(StateError('尚未选择家庭'), StackTrace.current)
        : await AsyncValue.guard(
            () => ref
                .read(todayRepositoryProvider)
                .load(householdId, petId: _petId),
          );
    if (!ref.mounted || generation != _refreshGeneration) return;
    if (result.value case final value?) {
      final merged = _mergeNewerTasks(value, _lastData);
      _lastData = merged;
      state = AsyncData(merged);
    } else {
      state = result;
    }
  }

  Future<void> selectPet(String? petId) async {
    _petId = petId;
    await refresh();
  }

  Future<CompletionResult> complete(TodayTask task) async {
    final current = state.requireValue;
    final visible = current.tasks
        .where((item) => item.id == task.id)
        .firstOrNull;
    if (visible == null ||
        visible.pendingSync ||
        visible.version != task.version ||
        visible.status == 'COMPLETED') {
      throw const ApiException('TASK_STATE_CHANGED', '任务状态已变化或正在同步，请先刷新班表。');
    }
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
          latestRecord: result.latestRecord,
          primaryRecord: result.latestRecord,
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

  Future<void> updateOccurrence(
    TodayTask task, {
    required bool cancel,
    DateTime? start,
  }) async {
    final current = state.value;
    if (current == null ||
        !current.canManageTasks ||
        !current.tasks.any(
          (t) => t.id == task.id && t.version == task.version && !t.pendingSync,
        )) {
      throw const ApiException('TASK_NOT_EDITABLE', '任务状态已变化，请刷新后重试');
    }
    try {
      await ref
          .read(todayRepositoryProvider)
          .updateOccurrence(
            current.householdId,
            task,
            cancel: cancel,
            start: start,
          );
    } finally {
      if (ref.mounted) await refresh();
    }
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

  Future<void> correctCompletionTime(
    TodayTask task, {
    required DateTime performedAt,
  }) async {
    final householdId = state.requireValue.householdId;
    final result = await ref
        .read(todayRepositoryProvider)
        .correctCompletionTime(householdId, task, performedAt: performedAt);
    _replaceTask(
      task.copyWith(
        version: result.taskVersion,
        status: 'COMPLETED',
        displayStatus: 'COMPLETED',
        latestRecord: result.latestRecord,
        primaryRecord: result.latestRecord,
        pendingSync: false,
      ),
    );
  }

  Future<void> undo(TodayTask original, CompletionResult completion) async {
    final householdId = state.requireValue.householdId;
    final reopened = await ref
        .read(todayRepositoryProvider)
        .undo(householdId, original, completion);
    _replaceTask(reopened);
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
    if (!ref.mounted) return;
    final current = state.value ?? _lastData;
    if (current == null) return;
    final tasks = current.tasks.map((task) {
      if (task.id != replacement.id || task.version > replacement.version) {
        return task;
      }
      return TodayTask(
        id: task.id,
        version: replacement.version,
        name: task.name,
        taskType: task.taskType,
        riskLevel: task.riskLevel,
        medicationSnapshot: task.medicationSnapshot,
        status: replacement.status,
        displayStatus: replacement.displayStatus,
        scheduledStartAt: task.scheduledStartAt,
        scheduledEndAt: task.scheduledEndAt,
        pet: task.pet,
        assignmentMode: task.assignmentMode,
        assigneeCount: task.assigneeCount,
        assignee: task.assignee,
        latestRecord: replacement.latestRecord,
        primaryRecord: replacement.primaryRecord,
        pendingSync: replacement.pendingSync,
      );
    }).toList();
    final completed = tasks.where((task) => task.status == 'COMPLETED').length;
    final total = tasks.where((task) => task.status != 'CANCELED').length;
    final next = current.copyWith(
      tasks: tasks,
      urgentTasks: tasks
          .where((task) => ['ACTIVE', 'OVERDUE'].contains(task.displayStatus))
          .toList(),
      progress: TodayProgress(
        completed: completed,
        total: total,
        ratio: total == 0 ? 0 : completed / total,
      ),
    );
    _lastData = next;
    if (!state.isLoading || _petId == current.selectedPetId) {
      state = AsyncData(next);
    }
  }

  TodayData _mergeNewerTasks(TodayData refreshed, TodayData? local) {
    if (local == null || local.selectedPetId != refreshed.selectedPetId) {
      return refreshed;
    }
    final localById = {for (final task in local.tasks) task.id: task};
    var mergedAny = false;
    final tasks = refreshed.tasks.map((task) {
      final localTask = localById[task.id];
      if (localTask == null || localTask.version <= task.version) return task;
      mergedAny = true;
      return localTask;
    }).toList();
    if (!mergedAny) return refreshed;
    final eligible = tasks.where((task) => task.status != 'CANCELED').toList();
    final completed = eligible
        .where((task) => task.status == 'COMPLETED')
        .length;
    return refreshed.copyWith(
      tasks: tasks,
      urgentTasks: tasks
          .where((task) => ['ACTIVE', 'OVERDUE'].contains(task.displayStatus))
          .toList(),
      progress: TodayProgress(
        completed: completed,
        total: eligible.length,
        ratio: eligible.isEmpty ? 0 : completed / eligible.length,
      ),
    );
  }
}
