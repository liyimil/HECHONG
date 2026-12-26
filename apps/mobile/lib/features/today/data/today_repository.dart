import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/database/app_database.dart';
import '../../../core/time/household_time.dart';
import 'today_models.dart';

class CompletionResult {
  const CompletionResult({
    required this.requestId,
    required this.taskVersion,
    this.recordId,
    this.latestRecord,
    this.queued = false,
  });
  final String requestId;
  final int taskVersion;
  final String? recordId;
  final LatestRecordSummary? latestRecord;
  final bool queued;
}

class CorrectionResult {
  const CorrectionResult({
    required this.requestId,
    required this.taskVersion,
    required this.latestRecord,
  });

  final String requestId;
  final int taskVersion;
  final LatestRecordSummary latestRecord;
}

class TodayRepository {
  TodayRepository(this._api, this._database, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;
  final DateTime Function() _clock;
  static const _timezone = 'Asia/Shanghai';
  final ApiClient _api;
  final AppDatabase _database;

  Future<TodayData> load(String householdId, {String? petId}) async {
    try {
      await flushPending(householdId);
      final response = await _api.dio.get<Map<String, dynamic>>(
        '/households/$householdId/today',
        queryParameters: {'timezone': _timezone, 'petId': ?petId},
      );
      final data = TodayData.fromJson(response.data!);
      await _cache(data);
      final reconciled = await _preferNewerCachedTasks(data);
      return reconciled.copyWith(
        offlineConflicts: await _conflicts(householdId),
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status != null && status < 500) {
        final failure = _api.mapError(error);
        if (failure.code == 'HOUSEHOLD_NOT_VISIBLE') {
          await _database.clearHousehold(householdId);
        }
        throw failure;
      }
      final cached = await _fromCache(householdId, petId: petId);
      if (cached != null) return cached;
      throw _api.mapError(error);
    }
  }

  final _inFlight = <String>{};

  Future<CompletionResult> complete(String householdId, TodayTask task) async {
    final requestId = const Uuid().v4();
    final performedAt = _clock().toUtc();
    final mutation = LocalMutation(
      requestId: requestId,
      householdId: householdId,
      resourceId: task.id,
      kind: 'COMPLETE_TASK',
      payloadJson: jsonEncode({
        'requestId': requestId,
        'expectedVersion': task.version,
        'performedAt': performedAt.toIso8601String(),
        'source': 'APP',
      }),
      createdAt: performedAt,
      state: 'SYNCING',
      attempts: 1,
    );
    _inFlight.add(requestId);
    try {
      // Commit the exact request before sending it. A process restart can
      // replay SYNCING rows even if the server already accepted the request.
      await _database.transaction(() async {
        final updated =
            await (_database.update(_database.localTasks)..where(
                  (row) =>
                      row.id.equals(task.id) &
                      row.householdId.equals(householdId) &
                      row.version.equals(task.version) &
                      row.pendingSync.equals(false),
                ))
                .write(
                  const LocalTasksCompanion(
                    status: Value('COMPLETED'),
                    displayStatus: Value('COMPLETED'),
                    pendingSync: Value(true),
                  ),
                );
        if (updated != 1) {
          throw const ApiException(
            'TASK_STATE_CHANGED',
            '任务状态已变化或正在同步，请先刷新班表。',
          );
        }
        await _database.into(_database.localMutations).insert(mutation);
      });
      try {
        return await _sendCompletion(mutation);
      } on DioException catch (error) {
        final failure = _api.mapError(error);
        if (!failure.isRetryable) {
          await _database.transaction(() async {
            await (_database.delete(
              _database.localMutations,
            )..where((row) => row.requestId.equals(requestId))).go();
            await _restoreTask(task);
          });
          throw failure;
        }
        await _requeue(mutation);
        return CompletionResult(
          requestId: requestId,
          taskVersion: task.version,
          queued: true,
        );
      }
    } finally {
      _inFlight.remove(requestId);
    }
  }

  Future<void> _requeue(LocalMutation mutation) async {
    await (_database.update(_database.localMutations)..where(
          (row) =>
              row.requestId.equals(mutation.requestId) &
              row.state.equals('SYNCING'),
        ))
        .write(const LocalMutationsCompanion(state: Value('PENDING')));
  }

  Future<CompletionResult> _sendCompletion(LocalMutation mutation) async {
    final payload = jsonDecode(mutation.payloadJson) as Map<String, dynamic>;
    final response = await _api.dio.post<Map<String, dynamic>>(
      '/households/${mutation.householdId}/care-tasks/${mutation.resourceId}/complete',
      data: payload,
    );
    final data = response.data!;
    final taskData = data['task']! as Map<String, dynamic>;
    final recordData = data['record']! as Map<String, dynamic>;
    final version = taskData['version'] as int;
    final record = LatestRecordSummary(
      id: recordData['id'] as String,
      type: 'COMPLETION',
      performedAt: DateTime.parse(recordData['performedAt'] as String),
      actor: PersonSummary(
        id: recordData['actorUserId'] as String? ?? '',
        nickname: '我',
      ),
    );
    await _database.transaction(() async {
      await (_database.update(_database.localTasks)..where(
            (row) =>
                row.id.equals(mutation.resourceId) &
                row.householdId.equals(mutation.householdId) &
                row.version.isSmallerOrEqualValue(version),
          ))
          .write(
            LocalTasksCompanion(
              version: Value(version),
              status: const Value('COMPLETED'),
              displayStatus: const Value('COMPLETED'),
              latestRecordId: Value(record.id),
              latestRecordType: Value(record.type),
              actorName: Value(record.actor.nickname),
              performedAt: Value(record.performedAt),
              primaryRecordId: Value(record.id),
              primaryRecordType: Value(record.type),
              primaryActorName: Value(record.actor.nickname),
              primaryPerformedAt: Value(record.performedAt),
              pendingSync: const Value(false),
            ),
          );
      await (_database.update(
        _database.localMutations,
      )..where((row) => row.requestId.equals(mutation.requestId))).write(
        const LocalMutationsCompanion(
          state: Value('SYNCED'),
          lastErrorCode: Value(null),
        ),
      );
    });
    return CompletionResult(
      requestId: mutation.requestId,
      taskVersion: version,
      recordId: record.id,
      latestRecord: record,
    );
  }

  Future<void> updateOccurrence(
    String householdId,
    TodayTask task, {
    required bool cancel,
    DateTime? start,
  }) async {
    if (cancel == (start != null)) throw ArgumentError('请选择改期或取消');
    final utc = start?.toUtc();
    final duration = task.scheduledEndAt.difference(task.scheduledStartAt);
    final requestId = const Uuid().v5(
      Namespace.url.value,
      'https://hepet.app/idempotency/occurrence/$householdId/${task.id}/${task.version}/${utc?.toIso8601String() ?? "cancel"}',
    );
    try {
      final response = await _api.dio.patch<Map<String, dynamic>>(
        '/households/$householdId/care-tasks/${task.id}',
        data: {
          'requestId': requestId,
          'expectedVersion': task.version,
          if (cancel) 'cancel': true,
          if (utc != null) ...{
            'scheduledStartAt': utc.toIso8601String(),
            'scheduledEndAt': utc.add(duration).toIso8601String(),
          },
        },
      );
      final updated = response.data!['task'] as Map<String, dynamic>;
      final version = updated['version'] as int;
      final status = updated['status'] as String;
      await (_database.update(_database.localTasks)..where(
            (row) =>
                row.id.equals(task.id) &
                row.version.isSmallerThanValue(version) &
                row.pendingSync.equals(false),
          ))
          .write(
            LocalTasksCompanion(
              version: Value(version),
              status: Value(status),
              displayStatus: Value(status),
              scheduledStartAt: Value(
                DateTime.parse(updated['scheduledStartAt'] as String),
              ),
              scheduledEndAt: Value(
                DateTime.parse(updated['scheduledEndAt'] as String),
              ),
            ),
          );
    } catch (error) {
      throw _api.mapError(error);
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

  Future<TodayTask> undo(
    String householdId,
    TodayTask original,
    CompletionResult completion,
  ) async {
    if (completion.queued) {
      await _database.transaction(() async {
        final removed =
            await (_database.delete(_database.localMutations)..where(
                  (row) =>
                      row.requestId.equals(completion.requestId) &
                      row.householdId.equals(householdId) &
                      row.resourceId.equals(original.id) &
                      row.state.equals('PENDING'),
                ))
                .go();
        if (removed != 1) {
          throw const ApiException(
            'SYNC_ALREADY_STARTED',
            '记录已开始同步，请刷新后核实家庭记录。',
          );
        }
        await _restoreTask(original);
      });
      return original.copyWith(pendingSync: false);
    }
    final recordId = completion.recordId;
    if (recordId == null) {
      throw const ApiException('RECORD_REQUIRED', '请刷新后核实家庭记录。');
    }
    return _revoke(householdId, original, recordId, completion.taskVersion);
  }

  Future<TodayTask> _revoke(
    String householdId,
    TodayTask task,
    String recordId,
    int version,
  ) async {
    final requestId = const Uuid().v5(
      Namespace.url.value,
      'https://hepet.app/idempotency/revoke/$householdId/$recordId/$version/NOT_PERFORMED',
    );
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/households/$householdId/care-records/$recordId/revoke',
        data: {
          'requestId': requestId,
          'expectedTaskVersion': version,
          'reasonCode': 'NOT_PERFORMED',
        },
      );
      final updated = response.data!['task'] as Map<String, dynamic>;
      final status = updated['status'] as String;
      final reopened = task.copyWith(
        version: updated['version'] as int,
        status: status,
        displayStatus: status,
        pendingSync: false,
        clearRecords: true,
      );
      await _restoreTask(reopened);
      return reopened;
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
    final record = _primaryRecordFor(task);
    if (record == null) {
      throw const ApiException(
        'PRIMARY_RECORD_REQUIRED',
        '当前展示的不是原始完成记录，请先查看审计记录并刷新任务。',
      );
    }
    await _revoke(householdId, task, record.id, task.version);
  }

  Future<CorrectionResult> correctCompletionTime(
    String householdId,
    TodayTask task, {
    required DateTime performedAt,
  }) async {
    final record = _primaryRecordFor(task);
    if (record == null) {
      throw const ApiException(
        'PRIMARY_RECORD_REQUIRED',
        '当前展示的不是有效完成记录，请先查看审计记录并刷新任务。',
      );
    }
    final performedAtUtc = performedAt.toUtc();
    final requestId = const Uuid().v5(
      Namespace.url.value,
      'https://hepet.app/idempotency/care-record-correction/'
      '$householdId/${record.id}/${task.version}/'
      '${performedAtUtc.toIso8601String()}/WRONG_TIME',
    );
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/households/$householdId/care-records/${record.id}/correct',
        data: {
          'requestId': requestId,
          'expectedTaskVersion': task.version,
          'performedAt': performedAtUtc.toIso8601String(),
          'reasonCode': 'WRONG_TIME',
          'source': 'APP',
        },
      );
      final data = response.data!;
      final taskData = data['task']! as Map<String, dynamic>;
      final recordData = data['appendedRecord']! as Map<String, dynamic>;
      final taskVersion = taskData['version'] as int;
      final latestRecord = LatestRecordSummary(
        id: recordData['id'] as String,
        type: recordData['type'] as String,
        performedAt: DateTime.parse(recordData['performedAt'] as String),
        actor: record.actor,
      );
      await (_database.update(_database.localTasks)..where(
            (row) =>
                row.id.equals(task.id) &
                row.version.isSmallerOrEqualValue(taskVersion),
          ))
          .write(
            LocalTasksCompanion(
              status: const Value('COMPLETED'),
              displayStatus: const Value('COMPLETED'),
              version: Value(taskVersion),
              latestRecordId: Value(latestRecord.id),
              latestRecordType: Value(latestRecord.type),
              actorName: Value(latestRecord.actor.nickname),
              performedAt: Value(latestRecord.performedAt),
              primaryRecordId: Value(latestRecord.id),
              primaryRecordType: Value(latestRecord.type),
              primaryActorName: Value(latestRecord.actor.nickname),
              primaryPerformedAt: Value(latestRecord.performedAt),
              pendingSync: const Value(false),
            ),
          );
      return CorrectionResult(
        requestId: requestId,
        taskVersion: taskVersion,
        latestRecord: latestRecord,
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

  final _flushes = <String, Future<void>>{};

  Future<void> flushPending(String householdId) => _flushes.putIfAbsent(
    householdId,
    () => _flushPending(householdId).whenComplete(() {
      _flushes.remove(householdId);
    }),
  );

  Future<void> _flushPending(String householdId) async {
    await (_database.delete(_database.localMutations)..where(
          (row) =>
              row.state.equals('SYNCED') &
              row.createdAt.isSmallerThanValue(
                _clock().subtract(const Duration(days: 7)),
              ),
        ))
        .go();
    final mutations =
        await (_database.select(_database.localMutations)
              ..where(
                (row) =>
                    row.state.isIn(['PENDING', 'SYNCING']) &
                    row.householdId.equals(householdId),
              )
              ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
            .get();
    for (final mutation in mutations) {
      if (mutation.kind != 'COMPLETE_TASK' ||
          !_inFlight.add(mutation.requestId)) {
        continue;
      }
      try {
        final claimed =
            await (_database.update(_database.localMutations)..where(
                  (row) =>
                      row.requestId.equals(mutation.requestId) &
                      row.state.isIn(['PENDING', 'SYNCING']) &
                      row.attempts.equals(mutation.attempts),
                ))
                .write(
                  LocalMutationsCompanion(
                    state: const Value('SYNCING'),
                    attempts: Value(mutation.attempts + 1),
                  ),
                );
        if (claimed == 0) continue;
        await _sendCompletion(mutation);
      } on DioException catch (error) {
        final apiError = _api.mapError(error);
        if (apiError.isRetryable) {
          await _requeue(mutation);
          return;
        }
        await _recordRejection(mutation, apiError);
      } finally {
        _inFlight.remove(mutation.requestId);
      }
    }
  }

  Future<void> _recordRejection(LocalMutation mutation, ApiException error) =>
      _database.transaction(() async {
        final duplicate = error.code == 'TASK_ALREADY_COMPLETED';
        final server = duplicate ? ConflictRecord.parse(error.details) : null;
        final task =
            await (_database.select(_database.localTasks)..where(
                  (row) =>
                      row.id.equals(mutation.resourceId) &
                      row.householdId.equals(mutation.householdId),
                ))
                .getSingleOrNull();
        final payload =
            jsonDecode(mutation.payloadJson) as Map<String, dynamic>;
        // Terminal rows are never replayed. Keep only the comparison needed
        // after midnight, a pet switch, or a failed dashboard refresh.
        final changed =
            await (_database.update(_database.localMutations)..where(
                  (row) =>
                      row.requestId.equals(mutation.requestId) &
                      row.state.equals('SYNCING'),
                ))
                .write(
                  LocalMutationsCompanion(
                    state: Value(duplicate ? 'CONFLICT' : 'FAILED'),
                    lastErrorCode: Value(error.code),
                    payloadJson: Value(
                      jsonEncode({
                        'performedAt': payload['performedAt'],
                        if (task != null)
                          'taskLabel': '${task.petName} · ${task.name}',
                        if (server != null) 'serverRecord': server.toJson(),
                      }),
                    ),
                  ),
                );
        if (changed == 0 || task == null || !task.pendingSync) return;
        if (server == null) {
          // A rejected optimistic completion is not proof of a completed task.
          await (_database.delete(
            _database.localTasks,
          )..where((row) => row.id.equals(task.id))).go();
          return;
        }
        await (_database.update(
          _database.localTasks,
        )..where((row) => row.id.equals(task.id))).write(
          LocalTasksCompanion(
            pendingSync: const Value(false),
            latestRecordId: Value(server.recordId),
            latestRecordType: Value(server.recordType),
            primaryRecordType: Value(server.recordType),
            actorName: Value(server.actorName),
            performedAt: Value(server.performedAt),
            primaryRecordId: Value(server.recordId),
            primaryActorName: Value(server.actorName),
            primaryPerformedAt: Value(server.performedAt),
          ),
        );
      });

  Future<List<OfflineConflict>> _conflicts(String householdId) async {
    final rows =
        await (_database.select(_database.localMutations)
              ..where(
                (row) =>
                    row.householdId.equals(householdId) &
                    row.state.isIn(['CONFLICT', 'FAILED']),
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
        taskLabel: payload['taskLabel'] as String?,
        serverRecord: ConflictRecord.parse(payload['serverRecord']),
      );
    }).toList();
  }

  Future<void> dismissConflict(String requestId) => (_database.delete(
    _database.localMutations,
  )..where((row) => row.requestId.equals(requestId))).go();

  Future<void> _cache(TodayData data) => _database.transaction(() async {
    final now = _clock();
    await (_database.delete(_database.localTasks)..where(
          (row) => row.cachedAt.isSmallerThanValue(
            now.subtract(const Duration(days: 7)),
          ),
        ))
        .go();
    final storedTasks = await (_database.select(
      _database.localTasks,
    )..where((row) => row.householdId.equals(data.householdId))).get();
    final storedById = {for (final task in storedTasks) task.id: task};
    final cacheableTasks = data.tasks.where((task) {
      final stored = storedById[task.id];
      return stored == null ||
          task.version > stored.version ||
          (task.version == stored.version && !stored.pendingSync);
    }).toList();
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
        cacheableTasks.map((task) {
          final latestRecord = task.latestRecord;
          final primaryRecord = _primaryRecordFor(task);
          return LocalTasksCompanion.insert(
            id: task.id,
            householdId: data.householdId,
            petId: task.pet.id,
            petName: task.pet.name,
            name: task.name,
            taskType: task.taskType,
            riskLevel: task.riskLevel,
            medicationSnapshotJson: Value(
              task.medicationSnapshot == null
                  ? null
                  : jsonEncode(task.medicationSnapshot),
            ),
            status: task.status,
            displayStatus: task.displayStatus,
            version: task.version,
            scheduledStartAt: task.scheduledStartAt,
            scheduledEndAt: task.scheduledEndAt,
            latestRecordId: Value(latestRecord?.id),
            latestRecordType: Value(latestRecord?.type),
            actorName: Value(latestRecord?.actor.nickname),
            performedAt: Value(latestRecord?.performedAt),
            primaryRecordId: Value(primaryRecord?.id),
            primaryRecordType: Value(primaryRecord?.type),
            primaryActorName: Value(primaryRecord?.actor.nickname),
            primaryPerformedAt: Value(primaryRecord?.performedAt),
            pendingSync: const Value(false),
            cachedAt: now,
          );
        }).toList(),
      );
    });
  });

  Future<TodayData> _preferNewerCachedTasks(TodayData data) async {
    final cached = await _database.cachedTasks(
      data.householdId,
      petId: data.selectedPetId,
    );
    final cachedById = {for (final task in cached) task.id: task};
    var replaced = false;
    final tasks = data.tasks.map((task) {
      final local = cachedById[task.id];
      if (local == null ||
          local.version < task.version ||
          (local.version == task.version && !local.pendingSync)) {
        return task;
      }
      replaced = true;
      return _taskFromLocal(local);
    }).toList();
    if (!replaced) return data;
    final eligible = tasks.where((task) => task.status != 'CANCELED').toList();
    final completed = eligible
        .where((task) => task.status == 'COMPLETED')
        .length;
    return data.copyWith(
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

  Future<TodayData?> _fromCache(String householdId, {String? petId}) async {
    final date = formatHouseholdTime(
      _clock(),
      _timezone,
      pattern: 'yyyy-MM-dd',
    );
    final cached = await _database.cachedTasks(householdId, petId: petId);
    final tasks = cached
        .where(
          (task) =>
              formatHouseholdTime(
                task.scheduledStartAt,
                _timezone,
                pattern: 'yyyy-MM-dd',
              ) ==
              date,
        )
        .toList();
    final conflicts = await _conflicts(householdId);
    if (tasks.isEmpty && conflicts.isEmpty) return null;
    final pets = await (_database.select(
      _database.localPets,
    )..where((row) => row.householdId.equals(householdId))).get();
    final models = tasks.map(_taskFromLocal).toList();
    final total = models.where((task) => task.status != 'CANCELED').length;
    final completed = models.where((task) => task.status == 'COMPLETED').length;
    return TodayData(
      householdId: householdId,
      date: date,
      timezone: _timezone,
      fromCache: true,
      offlineConflicts: conflicts,
      generatedAt: tasks.isEmpty
          ? conflicts.first.localPerformedAt
          : tasks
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
        total: total,
        ratio: total == 0 ? 0 : completed / total,
      ),
      urgentTasks: models
          .where((task) => ['ACTIVE', 'OVERDUE'].contains(task.displayStatus))
          .toList(),
      tasks: models,
    );
  }

  TodayTask _taskFromLocal(LocalTask task) {
    final latestRecord = _localRecord(
      id: task.latestRecordId,
      type:
          task.latestRecordType ??
          (task.latestRecordId != null && task.performedAt != null
              ? 'COMPLETION'
              : null),
      actorName: task.actorName,
      performedAt: task.performedAt,
    );
    final cachedPrimaryRecord = _localRecord(
      id: task.primaryRecordId,
      type: task.primaryRecordType,
      actorName: task.primaryActorName,
      performedAt: task.primaryPerformedAt,
    );
    final primaryRecord =
        cachedPrimaryRecord ??
        (latestRecord != null &&
                const ['COMPLETION', 'CORRECTION'].contains(latestRecord.type)
            ? latestRecord
            : null);
    return TodayTask(
      id: task.id,
      version: task.version,
      name: task.name,
      taskType: task.taskType,
      riskLevel: task.riskLevel,
      medicationSnapshot: task.medicationSnapshotJson == null
          ? null
          : MedicationSnapshot.fromJson(
              jsonDecode(task.medicationSnapshotJson!) as Map<String, dynamic>,
            ),
      status: task.status,
      displayStatus: task.displayStatus,
      scheduledStartAt: task.scheduledStartAt,
      scheduledEndAt: task.scheduledEndAt,
      pet: TaskPetSummary(id: task.petId, name: task.petName),
      assignmentMode: 'EVERYONE',
      assigneeCount: 0,
      latestRecord: latestRecord,
      primaryRecord: primaryRecord,
      pendingSync: task.pendingSync,
    );
  }

  Future<void> _restoreTask(TodayTask task) {
    final primaryRecord = _primaryRecordFor(task);
    return (_database.update(_database.localTasks)..where(
          (row) =>
              row.id.equals(task.id) &
              row.version.isSmallerOrEqualValue(task.version),
        ))
        .write(
          LocalTasksCompanion(
            status: Value(task.status),
            displayStatus: Value(task.displayStatus),
            version: Value(task.version),
            latestRecordId: Value(task.latestRecord?.id),
            latestRecordType: Value(task.latestRecord?.type),
            performedAt: Value(task.latestRecord?.performedAt),
            actorName: Value(task.latestRecord?.actor.nickname),
            primaryRecordId: Value(primaryRecord?.id),
            primaryRecordType: Value(primaryRecord?.type),
            primaryPerformedAt: Value(primaryRecord?.performedAt),
            primaryActorName: Value(primaryRecord?.actor.nickname),
            pendingSync: const Value(false),
          ),
        );
  }

  LatestRecordSummary? _localRecord({
    required String? id,
    required String? type,
    required String? actorName,
    required DateTime? performedAt,
  }) {
    if (id == null || type == null || performedAt == null) return null;
    return LatestRecordSummary(
      id: id,
      type: type,
      performedAt: performedAt,
      actor: PersonSummary(id: '', nickname: actorName ?? '家庭成员'),
    );
  }

  LatestRecordSummary? _primaryRecordFor(TodayTask task) {
    final primary = task.primaryRecord;
    if (primary != null) return primary;
    final latest = task.latestRecord;
    if (latest != null &&
        const ['COMPLETION', 'CORRECTION'].contains(latest.type)) {
      return latest;
    }
    return null;
  }
}
