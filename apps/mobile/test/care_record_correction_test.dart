import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/api/api_client.dart';
import 'package:hepet/core/api/api_exception.dart';
import 'package:hepet/core/database/app_database.dart';
import 'package:hepet/features/today/data/today_models.dart';
import 'package:hepet/features/today/data/today_repository.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest.dart' as tz;

class _MockApiClient extends Mock implements ApiClient {}

class _MockDio extends Mock implements Dio {}

void main() {
  setUpAll(tz.initializeTimeZones);
  late _MockApiClient api;
  late _MockDio dio;
  late AppDatabase database;
  late TodayRepository repository;

  TodayTask completedTask({
    LatestRecordSummary? record,
    LatestRecordSummary? primaryRecord,
    int version = 7,
  }) => TodayTask(
    id: 'task-1',
    version: version,
    name: '晚间用药',
    taskType: 'MEDICATION',
    riskLevel: 'HIGH',
    medicationSnapshot: const MedicationSnapshot(
      medicationName: '测试药',
      doseValue: '0.25',
      doseUnit: 'TABLET',
      administrationRoute: 'ORAL',
    ),
    status: 'COMPLETED',
    displayStatus: 'COMPLETED',
    scheduledStartAt: DateTime.utc(2026, 8, 5, 12),
    scheduledEndAt: DateTime.utc(2026, 8, 5, 13),
    pet: const TaskPetSummary(id: 'pet-1', name: '团子'),
    latestRecord:
        record ??
        LatestRecordSummary(
          id: 'record-1',
          type: 'COMPLETION',
          performedAt: DateTime.utc(2026, 8, 5, 12, 5),
          actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
        ),
    primaryRecord: primaryRecord,
  );

  Map<String, dynamic> correctionResponse() => {
    'task': {'id': 'task-1', 'version': 8, 'status': 'COMPLETED'},
    'originalRecord': {'id': 'record-1', 'validity': 'SUPERSEDED'},
    'appendedRecord': {
      'id': 'record-2',
      'type': 'CORRECTION',
      'validity': 'VALID',
      'replacesRecordId': 'record-1',
      'performedAt': '2026-08-05T12:20:00.000Z',
      'reasonCode': 'WRONG_TIME',
    },
  };

  setUp(() async {
    api = _MockApiClient();
    dio = _MockDio();
    when(() => api.dio).thenReturn(dio);
    database = AppDatabase(NativeDatabase.memory());
    final task = completedTask();
    await database
        .into(database.localTasks)
        .insert(
          LocalTasksCompanion.insert(
            id: task.id,
            householdId: 'household-1',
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
            latestRecordType: Value(task.latestRecord?.type),
            actorName: Value(task.latestRecord?.actor.nickname),
            performedAt: Value(task.latestRecord?.performedAt),
            primaryRecordId: Value(task.latestRecord?.id),
            primaryRecordType: Value(task.latestRecord?.type),
            primaryActorName: Value(task.latestRecord?.actor.nickname),
            primaryPerformedAt: Value(task.latestRecord?.performedAt),
            cachedAt: DateTime.utc(2026, 8, 5, 12),
          ),
        );
    repository = TodayRepository(
      api,
      database,
      clock: () => DateTime.utc(2026, 8, 5, 15, 59),
    );
  });

  tearDown(() => database.close());

  test('快捷撤销使用服务端重算的逾期状态和版本，重试不改变请求标识', () async {
    final sent = <Map<String, dynamic>>[];
    when(
      () => dio.post<Map<String, dynamic>>(
        '/households/household-1/care-records/record-1/revoke',
        data: any(named: 'data'),
      ),
    ).thenAnswer((call) async {
      sent.add(call.namedArguments[#data] as Map<String, dynamic>);
      return Response(
        requestOptions: RequestOptions(),
        data: {
          'task': {
            'id': 'task-1',
            'version': 8,
            'status': 'OVERDUE',
            'completedAt': null,
          },
        },
      );
    });
    const completion = CompletionResult(
      requestId: 'original',
      taskVersion: 7,
      recordId: 'record-1',
    );
    final original = completedTask().copyWith(
      status: 'ACTIVE',
      displayStatus: 'ACTIVE',
    );
    final reopened = await repository.undo('household-1', original, completion);
    expect(reopened.version, 8);
    expect(reopened.displayStatus, 'OVERDUE');
    expect(reopened.latestRecord, isNull);
    await repository.undo('household-1', original, completion);
    expect(sent.last, equals(sent.first));
    expect(sent.first['expectedTaskVersion'], 7);
    final cached = await database.select(database.localTasks).getSingle();
    expect(cached.status, 'OVERDUE');
    expect(cached.version, 8);
    expect(cached.primaryRecordId, isNull);
    expect(cached.latestRecordId, isNull);
  });

  test('取消本机补交同时恢复任务和移除队列，不会再次发送', () async {
    when(
      () => api.mapError(any()),
    ).thenReturn(const ApiException('NETWORK_ERROR', '离线'));
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenThrow(
      DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionError,
      ),
    );
    final original = completedTask().copyWith(
      status: 'ACTIVE',
      displayStatus: 'ACTIVE',
    );
    final result = await repository.complete('household-1', original);
    await repository.undo('household-1', original, result);
    await repository.flushPending('household-1');
    verify(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).called(1);
    expect(await database.select(database.localMutations).get(), isEmpty);
    final task = await database.select(database.localTasks).getSingle();
    expect(task.pendingSync, isFalse);
    expect(task.status, 'ACTIVE');
  });

  test('请求发出前已入队，刷新和重复点击不会二次发送', () async {
    final started = Completer<Map<String, dynamic>>();
    final response = Completer<Response<Map<String, dynamic>>>();
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer((call) {
      started.complete(call.namedArguments[#data] as Map<String, dynamic>);
      return response.future;
    });
    final task = completedTask().copyWith(
      status: 'ACTIVE',
      displayStatus: 'ACTIVE',
    );
    final pending = repository.complete('household-1', task);
    final payload = await started.future;
    final row = await database.select(database.localMutations).getSingle();
    expect(row.state, 'SYNCING');
    expect(jsonDecode(row.payloadJson), payload);
    expect(
      (await database.select(database.localTasks).getSingle()).pendingSync,
      isTrue,
    );
    await repository.flushPending('household-1');
    await expectLater(
      repository.complete('household-1', task),
      throwsA(isA<ApiException>()),
    );
    verify(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).called(1);
    response.complete(
      Response(
        requestOptions: RequestOptions(),
        data: {
          'task': {'version': 8},
          'record': {
            'id': 'confirmed',
            'actorUserId': 'user-1',
            'performedAt': payload['performedAt'],
          },
        },
      ),
    );
    final result = await pending;
    expect(result.requestId, row.requestId);
    expect(
      (await database.select(database.localMutations).getSingle()).state,
      'SYNCED',
    );
    expect(
      (await database.select(database.localTasks).getSingle()).primaryRecordId,
      'confirmed',
    );
  });

  test('在线提交被拒绝时回滚本地乐观状态，不能留待重试', () async {
    const failure = ApiException(
      'TASK_VERSION_CONFLICT',
      '已改期',
      statusCode: 409,
    );
    when(() => api.mapError(any())).thenReturn(failure);
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenThrow(DioException(requestOptions: RequestOptions()));
    final task = completedTask().copyWith(
      status: 'ACTIVE',
      displayStatus: 'ACTIVE',
    );
    await expectLater(
      repository.complete('household-1', task),
      throwsA(same(failure)),
    );
    expect(await database.select(database.localMutations).get(), isEmpty);
    final local = await database.select(database.localTasks).getSingle();
    expect(local.pendingSync, isFalse);
    expect(local.status, 'ACTIVE');
  });

  for (final duplicate in [true, false]) {
    test('跨日刷新失败仍可核对离线提交结果，且不重复提交：$duplicate', () async {
      await (database.update(
        database.localTasks,
      )).write(const LocalTasksCompanion(pendingSync: Value(true)));
      await database
          .into(database.localMutations)
          .insert(
            LocalMutationsCompanion.insert(
              requestId: 'local-request',
              householdId: 'household-1',
              resourceId: 'task-1',
              kind: 'COMPLETE_TASK',
              payloadJson: jsonEncode({
                'performedAt': '2026-08-05T15:59:00Z',
                'source': 'APP',
              }),
              createdAt: DateTime.utc(2026, 8, 5, 15, 59),
            ),
          );
      final rejection = ApiException(
        duplicate ? 'TASK_ALREADY_COMPLETED' : 'TASK_VERSION_CONFLICT',
        '拒绝',
        statusCode: 409,
        details: duplicate
            ? {
                'recordId': 'corrected',
                'recordType': 'CORRECTION',
                'actorName': '爸爸',
                'performedAt': '2026-08-05T15:53:00Z',
              }
            : null,
      );
      when(() => api.mapError(any())).thenReturn(rejection);
      when(
        () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
      ).thenThrow(DioException(requestOptions: RequestOptions()));
      when(
        () => dio.get<Map<String, dynamic>>(
          any(),
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: RequestOptions(),
          type: DioExceptionType.connectionError,
        ),
      );
      final first = await repository.load('household-1');
      if (duplicate) {
        expect(first.tasks.single.primaryRecord?.actor.nickname, '爸爸');
        expect(first.tasks.single.primaryRecord?.type, 'CORRECTION');
        expect(first.tasks.single.pendingSync, isFalse);
      } else {
        expect(first.tasks, isEmpty);
      }
      final next = TodayRepository(
        api,
        database,
        clock: () => DateTime.utc(2026, 8, 5, 16),
      );
      final data = await next.load('household-1');
      expect(data.tasks, isEmpty);
      final conflict = data.offlineConflicts.single;
      expect(conflict.taskLabel, '团子 · 晚间用药');
      expect(conflict.localPerformedAt, DateTime.utc(2026, 8, 5, 15, 59));
      expect(conflict.serverRecord?.actorName, duplicate ? '爸爸' : null);
      expect(
        conflict.serverRecord?.performedAt,
        duplicate ? DateTime.utc(2026, 8, 5, 15, 53) : null,
      );
      verify(
        () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
      ).called(1);
      await next.dismissConflict(conflict.requestId);
      expect(await database.select(database.localMutations).get(), isEmpty);
    });
  }

  test('完成请求响应丢失后原样重放，保留服务端幂等指纹', () async {
    final sent = <Map<String, dynamic>>[];
    when(
      () => api.mapError(any()),
    ).thenReturn(const ApiException('NETWORK_ERROR', '超时'));
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer((invocation) async {
      final payload = invocation.namedArguments[#data] as Map<String, dynamic>;
      sent.add(Map.of(payload));
      final options = RequestOptions();
      if (sent.length == 1) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        );
      }
      return Response(
        requestOptions: options,
        data: {
          'task': {'version': 8},
          'record': {'id': 'confirmed', 'performedAt': payload['performedAt']},
        },
      );
    });
    final result = await repository.complete(
      'household-1',
      completedTask().copyWith(status: 'ACTIVE', displayStatus: 'ACTIVE'),
    );
    expect(result.queued, isTrue);
    expect(
      (await database.select(database.localTasks).getSingle()).pendingSync,
      isTrue,
    );
    await repository.flushPending('another-household');
    expect(sent, hasLength(1));
    await Future.wait([
      repository.flushPending('household-1'),
      repository.flushPending('household-1'),
    ]);
    expect(sent, hasLength(2));
    expect(sent.last, equals(sent.first));
    expect(sent.last['requestId'], result.requestId);
    await expectLater(
      repository.undo('household-1', completedTask(), result),
      throwsA(isA<ApiException>()),
    );
    expect(
      (await database.select(database.localTasks).getSingle()).primaryRecordId,
      'confirmed',
    );
    expect(
      (await database.select(database.localMutations).getSingle()).state,
      'SYNCED',
    );
    expect(
      (await database.select(database.localTasks).getSingle()).pendingSync,
      isFalse,
    );
  });

  for (final revoked in [true, false]) {
    test('家庭不可见时清理缓存，普通 404 保留缓存但不展示：$revoked', () async {
      final options = RequestOptions();
      final failure = ApiException(
        revoked ? 'HOUSEHOLD_NOT_VISIBLE' : 'HTTP_404',
        '不可用',
        statusCode: 404,
      );
      when(() => api.mapError(any())).thenReturn(failure);
      when(
        () => dio.get<Map<String, dynamic>>(
          any(),
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: options,
          response: Response(requestOptions: options, statusCode: 404),
        ),
      );
      await expectLater(repository.load('household-1'), throwsA(same(failure)));
      expect(
        await database.cachedTasks('household-1'),
        hasLength(revoked ? 0 : 1),
      );
    });
  }

  test('本次改期保留时长，重试复用请求标识，取消只改当前实例', () async {
    final task = completedTask().copyWith(
      status: 'ACTIVE',
      displayStatus: 'ACTIVE',
    );
    final start = DateTime.utc(2026, 8, 5, 14);
    final requests = <Map<String, dynamic>>[];
    when(
      () => dio.patch<Map<String, dynamic>>(
        '/households/household-1/care-tasks/task-1',
        data: any(named: 'data'),
      ),
    ).thenAnswer((invocation) async {
      final body = invocation.namedArguments[#data] as Map<String, dynamic>;
      requests.add(body);
      return Response(
        data: {
          'task': {
            'version': (body['expectedVersion'] as int) + 1,
            'status': body['cancel'] == true ? 'CANCELED' : 'SCHEDULED',
            'scheduledStartAt': start.toIso8601String(),
            'scheduledEndAt': start
                .add(const Duration(hours: 1))
                .toIso8601String(),
          },
        },
        requestOptions: RequestOptions(),
      );
    });
    for (var i = 0; i < 2; i++) {
      await repository.updateOccurrence(
        'household-1',
        task,
        cancel: false,
        start: start,
      );
    }
    expect(requests.first, requests.last);
    expect(requests.first['scheduledStartAt'], '2026-08-05T14:00:00.000Z');
    expect(requests.first['scheduledEndAt'], '2026-08-05T15:00:00.000Z');
    await repository.updateOccurrence(
      'household-1',
      task.copyWith(version: 8),
      cancel: true,
    );
    expect(
      requests.last.keys,
      unorderedEquals(['requestId', 'expectedVersion', 'cancel']),
    );
    final cached = await database.select(database.localTasks).getSingle();
    expect(cached.version, 9);
    expect(cached.status, 'CANCELED');
    expect(cached.scheduledStartAt.toUtc(), start);
  });

  test('纠正完成时间携带当前任务版本并保留审计原因', () async {
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer(
      (invocation) async => Response<Map<String, dynamic>>(
        data: correctionResponse(),
        requestOptions: RequestOptions(
          path: invocation.positionalArguments.first as String,
        ),
      ),
    );

    final result = await repository.correctCompletionTime(
      'household-1',
      completedTask(),
      performedAt: DateTime.utc(2026, 8, 5, 12, 20),
    );

    final data =
        verify(
              () => dio.post<Map<String, dynamic>>(
                '/households/household-1/care-records/record-1/correct',
                data: captureAny(named: 'data'),
              ),
            ).captured.single
            as Map<String, dynamic>;
    expect(data['requestId'], isA<String>());
    expect((data['requestId']! as String).length, 36);
    expect(data['expectedTaskVersion'], 7);
    expect(data['performedAt'], '2026-08-05T12:20:00.000Z');
    expect(data['reasonCode'], 'WRONG_TIME');
    expect(data['source'], 'APP');
    expect(result.taskVersion, 8);
    expect(result.latestRecord.id, 'record-2');
    expect(result.latestRecord.type, 'CORRECTION');
    expect(result.latestRecord.actor.nickname, '妈妈');

    final stored = await database.select(database.localTasks).getSingle();
    expect(stored.version, 8);
    expect(stored.latestRecordId, 'record-2');
    expect(stored.latestRecordType, 'CORRECTION');
    expect(stored.actorName, '妈妈');
    expect(stored.performedAt?.toUtc(), DateTime.utc(2026, 8, 5, 12, 20));
    expect(stored.primaryRecordId, 'record-2');
    expect(stored.primaryRecordType, 'CORRECTION');
    expect(stored.primaryActorName, '妈妈');
    expect(
      stored.primaryPerformedAt?.toUtc(),
      DateTime.utc(2026, 8, 5, 12, 20),
    );
  });

  test('同一纠正输入重试时复用幂等请求ID', () async {
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer(
      (invocation) async => Response<Map<String, dynamic>>(
        data: correctionResponse(),
        requestOptions: RequestOptions(
          path: invocation.positionalArguments.first as String,
        ),
      ),
    );

    for (var attempt = 0; attempt < 2; attempt++) {
      await repository.correctCompletionTime(
        'household-1',
        completedTask(),
        performedAt: DateTime.utc(2026, 8, 5, 12, 20),
      );
    }

    final payloads = verify(
      () => dio.post<Map<String, dynamic>>(
        '/households/household-1/care-records/record-1/correct',
        data: captureAny(named: 'data'),
      ),
    ).captured.cast<Map<String, dynamic>>();
    expect(payloads, hasLength(2));
    expect(payloads[0]['requestId'], payloads[1]['requestId']);
  });

  test('过期今日响应不会覆盖已纠正的较高版本', () async {
    final staleResponse = Completer<Response<Map<String, dynamic>>>();
    final getStarted = Completer<void>();
    when(
      () => dio.get<Map<String, dynamic>>(
        any(),
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer((_) {
      getStarted.complete();
      return staleResponse.future;
    });
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer(
      (invocation) async => Response<Map<String, dynamic>>(
        data: correctionResponse(),
        requestOptions: RequestOptions(
          path: invocation.positionalArguments.first as String,
        ),
      ),
    );
    final staleData = TodayData(
      householdId: 'household-1',
      date: '2026-08-05',
      timezone: 'Asia/Shanghai',
      generatedAt: DateTime.utc(2026, 8, 5, 12),
      pets: const [],
      progress: const TodayProgress(completed: 1, total: 1, ratio: 1),
      urgentTasks: const [],
      tasks: [completedTask()],
    );

    final staleLoad = repository.load('household-1');
    await getStarted.future;
    await repository.correctCompletionTime(
      'household-1',
      completedTask(),
      performedAt: DateTime.utc(2026, 8, 5, 12, 20),
    );
    staleResponse.complete(
      Response<Map<String, dynamic>>(
        data: jsonDecode(jsonEncode(staleData)) as Map<String, dynamic>,
        requestOptions: RequestOptions(path: '/households/household-1/today'),
      ),
    );

    final loaded = await staleLoad;
    expect(loaded.fromCache, isFalse);
    expect(loaded.tasks.single.version, 8);
    expect(loaded.tasks.single.primaryRecord?.id, 'record-2');
    final stored = await database.select(database.localTasks).getSingle();
    expect(stored.version, 8);
    expect(stored.latestRecordId, 'record-2');
  });

  test('延迟的纠正响应不会降级较新的本地任务', () async {
    await (database.update(
      database.localTasks,
    )..where((row) => row.id.equals('task-1'))).write(
      LocalTasksCompanion(
        version: const Value(9),
        latestRecordId: const Value('record-3'),
        latestRecordType: const Value('CORRECTION'),
        actorName: const Value('爸爸'),
        performedAt: Value(DateTime.utc(2026, 8, 5, 12, 30)),
        primaryRecordId: const Value('record-3'),
        primaryRecordType: const Value('CORRECTION'),
        primaryActorName: const Value('爸爸'),
        primaryPerformedAt: Value(DateTime.utc(2026, 8, 5, 12, 30)),
      ),
    );
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer(
      (invocation) async => Response<Map<String, dynamic>>(
        data: correctionResponse(),
        requestOptions: RequestOptions(
          path: invocation.positionalArguments.first as String,
        ),
      ),
    );

    final result = await repository.correctCompletionTime(
      'household-1',
      completedTask(),
      performedAt: DateTime.utc(2026, 8, 5, 12, 20),
    );

    expect(result.taskVersion, 8);
    final stored = await database.select(database.localTasks).getSingle();
    expect(stored.version, 9);
    expect(stored.latestRecordId, 'record-3');
    expect(stored.actorName, '爸爸');
    expect(stored.primaryRecordId, 'record-3');
    expect(stored.primaryActorName, '爸爸');
  });

  test('延迟的完成响应不会覆盖较新的额外执行和主记录', () async {
    final response = Completer<Response<Map<String, dynamic>>>();
    final requestStarted = Completer<void>();
    when(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).thenAnswer((_) {
      requestStarted.complete();
      return response.future;
    });

    final pending = repository.complete('household-1', completedTask());
    await requestStarted.future;
    await (database.update(
      database.localTasks,
    )..where((row) => row.id.equals('task-1'))).write(
      LocalTasksCompanion(
        version: const Value(9),
        latestRecordId: const Value('record-extra-3'),
        latestRecordType: const Value('EXTRA_EXECUTION'),
        actorName: const Value('爸爸'),
        performedAt: Value(DateTime.utc(2026, 8, 5, 12, 40)),
        primaryRecordId: const Value('record-primary-3'),
        primaryRecordType: const Value('CORRECTION'),
        primaryActorName: const Value('妈妈'),
        primaryPerformedAt: Value(DateTime.utc(2026, 8, 5, 12, 30)),
      ),
    );
    response.complete(
      Response<Map<String, dynamic>>(
        data: {
          'task': {'id': 'task-1', 'version': 8, 'status': 'COMPLETED'},
          'record': {
            'id': 'record-2',
            'actorUserId': 'user-1',
            'performedAt': '2026-08-05T12:20:00.000Z',
          },
        },
        requestOptions: RequestOptions(
          path: '/households/household-1/care-tasks/task-1/complete',
        ),
      ),
    );

    final result = await pending;
    expect(result.taskVersion, 8);
    final stored = await database.select(database.localTasks).getSingle();
    expect(stored.version, 9);
    expect(stored.latestRecordId, 'record-extra-3');
    expect(stored.latestRecordType, 'EXTRA_EXECUTION');
    expect(stored.actorName, '爸爸');
    expect(stored.primaryRecordId, 'record-primary-3');
    expect(stored.primaryRecordType, 'CORRECTION');
    expect(stored.primaryActorName, '妈妈');
  });

  test('离线重载分别保留最新额外执行和主完成记录', () async {
    final primaryRecord = LatestRecordSummary(
      id: 'record-primary',
      type: 'COMPLETION',
      performedAt: DateTime.utc(2026, 8, 5, 12, 5),
      actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
    );
    final latestRecord = LatestRecordSummary(
      id: 'record-extra',
      type: 'EXTRA_EXECUTION',
      performedAt: DateTime.utc(2026, 8, 5, 12, 30),
      actor: const PersonSummary(id: 'user-2', nickname: '爸爸'),
    );
    final onlineData = TodayData(
      householdId: 'household-1',
      date: '2026-08-05',
      timezone: 'Asia/Shanghai',
      generatedAt: DateTime.utc(2026, 8, 5, 12, 35),
      pets: const [PetSummary(id: 'pet-1', name: '团子', species: 'CAT')],
      progress: const TodayProgress(completed: 1, total: 1, ratio: 1),
      urgentTasks: const [],
      tasks: [
        completedTask(
          record: latestRecord,
          primaryRecord: primaryRecord,
          version: 8,
        ),
      ],
    );
    final onlineJson =
        jsonDecode(jsonEncode(onlineData.toJson())) as Map<String, dynamic>;
    var requestCount = 0;
    when(
      () => dio.get<Map<String, dynamic>>(
        any(),
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer((invocation) async {
      final requestOptions = RequestOptions(
        path: invocation.positionalArguments.first as String,
      );
      requestCount += 1;
      if (requestCount == 1) {
        return Response<Map<String, dynamic>>(
          data: onlineJson,
          requestOptions: requestOptions,
        );
      }
      throw DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.connectionError,
        error: StateError('offline'),
      );
    });

    final online = await repository.load('household-1');
    expect(online.tasks.single.latestRecord?.id, 'record-extra');
    expect(online.tasks.single.primaryRecord?.id, 'record-primary');

    final offline = await repository.load('household-1');
    final restored = offline.tasks.single;
    expect(offline.copyWith().fromCache, isTrue);
    expect(offline.date, '2026-08-05');
    expect(restored.copyWith().medicationSnapshot?.doseValue, '0.25');
    expect(restored.medicationSnapshot?.medicationName, '测试药');
    final nextDay = TodayRepository(
      api,
      database,
      clock: () => DateTime.utc(2026, 8, 5, 16),
    );
    const failure = ApiException('NETWORK_ERROR', '离线');
    when(() => api.mapError(any())).thenReturn(failure);
    await expectLater(nextDay.load('household-1'), throwsA(same(failure)));
    expect(restored.latestRecord?.id, 'record-extra');
    expect(restored.latestRecord?.type, 'EXTRA_EXECUTION');
    expect(restored.latestRecord?.actor.nickname, '爸爸');
    expect(restored.primaryRecord?.id, 'record-primary');
    expect(restored.primaryRecord?.type, 'COMPLETION');
    expect(restored.primaryRecord?.actor.nickname, '妈妈');
  });

  test('没有有效完成记录时不发送纠正请求', () async {
    final task = completedTask(
      record: LatestRecordSummary(
        id: 'record-2',
        type: 'REVOCATION',
        performedAt: DateTime.utc(2026, 8, 5, 12, 10),
        actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
      ),
    );

    await expectLater(
      repository.correctCompletionTime(
        'household-1',
        task,
        performedAt: DateTime.utc(2026, 8, 5, 12, 20),
      ),
      throwsA(
        isA<ApiException>().having(
          (error) => error.code,
          'code',
          'PRIMARY_RECORD_REQUIRED',
        ),
      ),
    );
    verifyNever(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    );
  });
}
