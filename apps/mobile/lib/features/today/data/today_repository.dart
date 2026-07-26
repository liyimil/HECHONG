import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/database/app_database.dart';
import 'today_models.dart';

class CompletionResult {
  const CompletionResult({
    required this.requestId,
    required this.taskVersion,
    this.recordId,
    this.queued = false,
  });
  final String requestId;
  final int taskVersion;
  final String? recordId;
  final bool queued;
}

class TodayRepository {
  TodayRepository(this._api, this._database);
  final ApiClient _api;
  final AppDatabase _database;

  Future<TodayData> load(String householdId, {String? petId}) async {
    try {
      await flushPending();
      final response = await _api.dio.get<Map<String, dynamic>>(
        '/households/$householdId/today',
        queryParameters: {'timezone': 'Asia/Shanghai', 'petId': ?petId},
      );
      final data = TodayData.fromJson(response.data!);
      await _cache(data);
      return data.copyWith(offlineConflicts: await _conflicts(householdId));
    } catch (error) {
      final cached = await _fromCache(householdId, petId: petId);
      if (cached != null) return cached;
      throw _api.mapError(error);
    }
  }

  Future<CompletionResult> complete(String householdId, TodayTask task) async {
    final requestId = const Uuid().v4();
    final performedAt = DateTime.now().toUtc();
    final onlinePayload = {
      'requestId': requestId,
      'expectedVersion': task.version,
      'performedAt': performedAt.toIso8601String(),
      'source': 'APP',
    };
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/households/$householdId/care-tasks/${task.id}/complete',
        data: onlinePayload,
      );
      final data = response.data!;
      final taskData = data['task']! as Map<String, dynamic>;
      final recordData = data['record']! as Map<String, dynamic>;
      await (_database.update(
        _database.localTasks,
      )..where((row) => row.id.equals(task.id))).write(
        LocalTasksCompanion(
          status: const Value('COMPLETED'),
          displayStatus: const Value('COMPLETED'),
          version: Value(taskData['version'] as int),
          latestRecordId: Value(recordData['id'] as String),
          performedAt: Value(
            DateTime.parse(recordData['performedAt'] as String),
          ),
          pendingSync: const Value(false),
        ),
      );
      return CompletionResult(
        requestId: requestId,
        taskVersion: taskData['version'] as int,
        recordId: recordData['id'] as String,
      );
    } catch (error) {
      final apiError = _api.mapError(error);
      if (!apiError.isRetryable) throw apiError;
      final offlinePayload = {...onlinePayload, 'source': 'OFFLINE'};
      await _database
          .into(_database.localMutations)
          .insertOnConflictUpdate(
            LocalMutationsCompanion.insert(
              requestId: requestId,
              householdId: householdId,
              resourceId: task.id,
              kind: 'COMPLETE_TASK',
              payloadJson: jsonEncode(offlinePayload),
              createdAt: performedAt,
            ),
          );
      await (_database.update(
        _database.localTasks,
      )..where((row) => row.id.equals(task.id))).write(
        const LocalTasksCompanion(
          status: Value('COMPLETED'),
          displayStatus: Value('COMPLETED'),
          pendingSync: Value(true),
        ),
      );
      return CompletionResult(
        requestId: requestId,
        taskVersion: task.version,
        queued: true,
      );
    }
  }

  Future<void> skip(
    String householdId,
    TodayTask task, {
    required String reasonCode,
  }) async {
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/households/$householdId/care-tasks/${task.id}/skip',
        data: {
          'requestId': const Uuid().v4(),
          'expectedVersion': task.version,
          'reasonCode': reasonCode,
          'source': 'APP',
        },
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<void> undo(
    String householdId,
    TodayTask original,
    CompletionResult completion,
  ) async {
    if (completion.queued) {
      await (_database.delete(
        _database.localMutations,
      )..where((row) => row.requestId.equals(completion.requestId))).go();
      await _restoreTask(original);
      return;
    }
    final recordId = completion.recordId;
    if (recordId == null) return;
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/households/$householdId/care-records/$recordId/revoke',
        data: {
          'requestId': const Uuid().v4(),
          'expectedTaskVersion': completion.taskVersion,
          'reasonCode': 'NOT_PERFORMED',
        },
      );
      await _restoreTask(
        original.copyWith(version: completion.taskVersion + 1),
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<void> recordExtraExecution(
    String householdId,
    TodayTask task, {
    required String reasonCode,
  }) async {
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/households/$householdId/care-tasks/${task.id}/extra-executions',
        data: {
          'requestId': const Uuid().v4(),
          'expectedVersion': task.version,
          'confirmed': true,
          'reasonCode': reasonCode,
          'performedAt': DateTime.now().toUtc().toIso8601String(),
        },
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<void> revokeCompletion(String householdId, TodayTask task) async {
    final record = task.latestRecord;
    if (record == null ||
        !const ['COMPLETION', 'CORRECTION'].contains(record.type)) {
      throw const ApiException(
        'PRIMARY_RECORD_REQUIRED',
        '当前展示的不是原始完成记录，请先查看审计记录并刷新任务。',
      );
    }
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/households/$householdId/care-records/${record.id}/revoke',
        data: {
          'requestId': const Uuid().v4(),
          'expectedTaskVersion': task.version,
          'reasonCode': 'NOT_PERFORMED',
        },
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<Map<String, dynamic>> audit(String householdId, String taskId) async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>(
        '/households/$householdId/care-tasks/$taskId/audit',
      );
      return response.data!;
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<void> flushPending() async {
    await (_database.delete(_database.localMutations)..where(
          (row) =>
              row.state.equals('SYNCED') &
              row.createdAt.isSmallerThanValue(
                DateTime.now().subtract(const Duration(days: 7)),
              ),
        ))
        .go();
    final mutations =
        await (_database.select(_database.localMutations)
              ..where((row) => row.state.isIn(['PENDING', 'SYNCING']))
              ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
            .get();
    for (final mutation in mutations) {
      try {
        await (_database.update(
          _database.localMutations,
        )..where((row) => row.requestId.equals(mutation.requestId))).write(
          LocalMutationsCompanion(
            state: const Value('SYNCING'),
            attempts: Value(mutation.attempts + 1),
          ),
        );
        if (mutation.kind == 'COMPLETE_TASK') {
          final payload =
              jsonDecode(mutation.payloadJson) as Map<String, dynamic>;
          final response = await _api.dio.post<Map<String, dynamic>>(
            '/households/${mutation.householdId}/care-tasks/${mutation.resourceId}/complete',
            data: payload,
          );
          final data = response.data!;
          final taskData = data['task']! as Map<String, dynamic>;
          final recordData = data['record']! as Map<String, dynamic>;
          await (_database.update(
            _database.localTasks,
          )..where((row) => row.id.equals(mutation.resourceId))).write(
            LocalTasksCompanion(
              version: Value(taskData['version'] as int),
              latestRecordId: Value(recordData['id'] as String),
              pendingSync: const Value(false),
            ),
          );
        }
        await (_database.update(
          _database.localMutations,
        )..where((row) => row.requestId.equals(mutation.requestId))).write(
          const LocalMutationsCompanion(
            state: Value('SYNCED'),
            lastErrorCode: Value(null),
          ),
        );
      } on DioException catch (error) {
        final apiError = _api.mapError(error);
        if (apiError.isRetryable) return;
        await (_database.update(
          _database.localMutations,
        )..where((row) => row.requestId.equals(mutation.requestId))).write(
          LocalMutationsCompanion(
            state: Value(
              apiError.code == 'TASK_ALREADY_COMPLETED' ? 'CONFLICT' : 'FAILED',
            ),
            lastErrorCode: Value(apiError.code),
          ),
        );
        await (_database.update(_database.localTasks)
              ..where((row) => row.id.equals(mutation.resourceId)))
            .write(const LocalTasksCompanion(pendingSync: Value(false)));
      }
    }
  }

  Future<List<OfflineConflict>> _conflicts(String householdId) async {
    final rows =
        await (_database.select(_database.localMutations)
              ..where(
                (row) =>
                    row.householdId.equals(householdId) &
                    row.state.equals('CONFLICT'),
              )
              ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
            .get();
    return rows.map((row) {
      final payload = jsonDecode(row.payloadJson) as Map<String, dynamic>;
      return OfflineConflict(
        requestId: row.requestId,
        taskId: row.resourceId,
        localPerformedAt: DateTime.parse(payload['performedAt']! as String),
        code: row.lastErrorCode ?? 'SYNC_CONFLICT',
      );
    }).toList();
  }

  Future<void> dismissConflict(String requestId) => (_database.delete(
    _database.localMutations,
  )..where((row) => row.requestId.equals(requestId))).go();

  Future<void> _cache(TodayData data) => _database.transaction(() async {
    final now = DateTime.now();
    await (_database.delete(_database.localTasks)..where(
          (row) => row.cachedAt.isSmallerThanValue(
            now.subtract(const Duration(days: 7)),
          ),
        ))
        .go();
    await _database.batch((batch) {
      batch.insertAllOnConflictUpdate(
        _database.localPets,
        data.pets
            .map(
              (pet) => LocalPetsCompanion.insert(
                id: pet.id,
                householdId: data.householdId,
                name: pet.name,
                species: pet.species,
                avatarUrl: Value(pet.avatarUrl),
                updatedAt: now,
              ),
            )
            .toList(),
      );
      batch.insertAllOnConflictUpdate(
        _database.localTasks,
        data.tasks
            .map(
              (task) => LocalTasksCompanion.insert(
                id: task.id,
                householdId: data.householdId,
                petId: task.pet.id,
                petName: task.pet.name,
                name: task.name,
                taskType: task.taskType,
                riskLevel: task.riskLevel,
                status: task.status,
                displayStatus: task.displayStatus,
                version: task.version,
                scheduledStartAt: task.scheduledStartAt,
                scheduledEndAt: task.scheduledEndAt,
                latestRecordId: Value(task.latestRecord?.id),
                actorName: Value(task.latestRecord?.actor.nickname),
                performedAt: Value(task.latestRecord?.performedAt),
                cachedAt: now,
              ),
            )
            .toList(),
      );
    });
  });

  Future<TodayData?> _fromCache(String householdId, {String? petId}) async {
    final tasks = await _database.cachedTasks(householdId, petId: petId);
    if (tasks.isEmpty) return null;
    final pets = await (_database.select(
      _database.localPets,
    )..where((row) => row.householdId.equals(householdId))).get();
    final models = tasks.map(_taskFromLocal).toList();
    final completed = models.where((task) => task.status == 'COMPLETED').length;
    return TodayData(
      householdId: householdId,
      date: DateTime.now().toIso8601String().substring(0, 10),
      timezone: 'Asia/Shanghai',
      generatedAt: tasks
          .map((task) => task.cachedAt)
          .reduce((a, b) => a.isAfter(b) ? a : b),
      pets: pets
          .map(
            (pet) => PetSummary(
              id: pet.id,
              name: pet.name,
              species: pet.species,
              avatarUrl: pet.avatarUrl,
            ),
          )
          .toList(),
      selectedPetId: petId,
      progress: TodayProgress(
        completed: completed,
        total: models.length,
        ratio: completed / models.length,
      ),
      urgentTasks: models
          .where((task) => ['ACTIVE', 'OVERDUE'].contains(task.displayStatus))
          .toList(),
      tasks: models,
    );
  }

  TodayTask _taskFromLocal(LocalTask task) => TodayTask(
    id: task.id,
    version: task.version,
    name: task.name,
    taskType: task.taskType,
    riskLevel: task.riskLevel,
    status: task.status,
    displayStatus: task.displayStatus,
    scheduledStartAt: task.scheduledStartAt,
    scheduledEndAt: task.scheduledEndAt,
    pet: TaskPetSummary(id: task.petId, name: task.petName),
    assignmentMode: 'EVERYONE',
    assigneeCount: 0,
    latestRecord: task.latestRecordId == null || task.performedAt == null
        ? null
        : LatestRecordSummary(
            id: task.latestRecordId!,
            type: 'COMPLETION',
            performedAt: task.performedAt!,
            actor: PersonSummary(id: '', nickname: task.actorName ?? '家庭成员'),
          ),
    pendingSync: task.pendingSync,
  );

  Future<void> _restoreTask(TodayTask task) =>
      (_database.update(
        _database.localTasks,
      )..where((row) => row.id.equals(task.id))).write(
        LocalTasksCompanion(
          status: Value(task.status),
          displayStatus: Value(task.displayStatus),
          version: Value(task.version),
          latestRecordId: Value(task.latestRecord?.id),
          performedAt: Value(task.latestRecord?.performedAt),
          actorName: Value(task.latestRecord?.actor.nickname),
          pendingSync: const Value(false),
        ),
      );
}
