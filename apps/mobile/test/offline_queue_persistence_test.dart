import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/api/api_client.dart';
import 'package:hepet/core/database/app_database.dart';
import 'package:hepet/features/today/data/today_models.dart';
import 'package:hepet/features/today/data/today_repository.dart';
import 'package:mocktail/mocktail.dart';

class _Api extends Mock implements ApiClient {}

class _Dio extends Mock implements Dio {}

Future<void> _submitAndWait((String, SendPort) args) async {
  final (path, port) = args;
  final database = AppDatabase(NativeDatabase(File(path)));
  final api = _Api();
  final dio = _Dio();
  when(() => api.dio).thenReturn(dio);
  final wait = ReceivePort();
  when(
    () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
  ).thenAnswer((call) async {
    port.send(call.namedArguments[#data]);
    await wait.first;
    throw StateError('unexpected response');
  });
  final task = TodayTask(
    id: 't',
    version: 3,
    name: '晚间用药',
    taskType: 'MEDICATION',
    riskLevel: 'HIGH',
    status: 'ACTIVE',
    displayStatus: 'ACTIVE',
    scheduledStartAt: DateTime.utc(2026, 7, 18, 12),
    scheduledEndAt: DateTime.utc(2026, 7, 18, 13),
    pet: const TaskPetSummary(id: 'p', name: '团子'),
  );
  await database
      .into(database.localTasks)
      .insert(
        LocalTasksCompanion.insert(
          id: task.id,
          householdId: 'h',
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
          cachedAt: DateTime.now(),
        ),
      );
  await TodayRepository(api, database).complete('h', task);
}

void main() {
  test('首次请求等待响应时终止执行隔离区，重开 SQLite 后只补交一次相同请求', () async {
    final directory = await Directory.systemTemp.createTemp(
      'hepet-request-restart-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File(
      '${directory.path}${Platform.pathSeparator}restart.sqlite',
    );
    final requests = ReceivePort();
    final exited = ReceivePort();
    addTearDown(requests.close);
    addTearDown(exited.close);
    final worker = await Isolate.spawn(
      _submitAndWait,
      (file.path, requests.sendPort),
      onExit: exited.sendPort,
      onError: requests.sendPort,
    );
    addTearDown(() => worker.kill(priority: Isolate.immediate));
    final sent = await requests.first.timeout(const Duration(seconds: 10));
    expect(sent, isA<Map<String, dynamic>>());
    worker.kill(priority: Isolate.immediate);
    await exited.first.timeout(const Duration(seconds: 5));
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final stored = await db.select(db.localMutations).getSingle();
    expect(stored.state, 'SYNCING');
    expect(jsonDecode(stored.payloadJson), sent);
    expect((await db.select(db.localTasks).getSingle()).pendingSync, isTrue);
    final api = _Api();
    final dio = _Dio();
    when(() => api.dio).thenReturn(dio);
    when(
      () => dio.post<Map<String, dynamic>>(
        '/households/h/care-tasks/t/complete',
        data: any(named: 'data'),
      ),
    ).thenAnswer((call) async {
      final replay = call.namedArguments[#data] as Map<String, dynamic>;
      expect(replay, sent);
      return Response(
        requestOptions: RequestOptions(),
        data: {
          'task': {'version': 4},
          'record': {
            'id': 'r',
            'actorUserId': 'user',
            'performedAt': replay['performedAt'],
          },
        },
      );
    });
    final repository = TodayRepository(api, db);
    await repository.flushPending('h');
    await repository.flushPending('h');
    verify(
      () => dio.post<Map<String, dynamic>>(any(), data: any(named: 'data')),
    ).called(1);
    final confirmed = await db.select(db.localTasks).getSingle();
    expect(confirmed.primaryRecordId, 'r');
    expect(confirmed.pendingSync, isFalse);
    expect((await db.select(db.localMutations).getSingle()).state, 'SYNCED');
  });
  test('离线队列关闭并重开数据库后保留原 requestId 和状态', () async {
    final directory = await Directory.systemTemp.createTemp(
      'hepet-offline-queue-',
    );
    final file = File('${directory.path}${Platform.pathSeparator}queue.sqlite');
    const requestId = '11111111-1111-4111-8111-111111111111';
    const householdId = '22222222-2222-4222-8222-222222222222';
    const taskId = '33333333-3333-4333-8333-333333333333';
    final performedAt = DateTime.utc(2026, 7, 18, 8, 3);

    final first = AppDatabase(NativeDatabase(file));
    await first
        .into(first.localMutations)
        .insert(
          LocalMutationsCompanion.insert(
            requestId: requestId,
            householdId: householdId,
            resourceId: taskId,
            kind: 'COMPLETE_TASK',
            payloadJson: jsonEncode({
              'requestId': requestId,
              'expectedVersion': 1,
              'performedAt': performedAt.toIso8601String(),
              'source': 'OFFLINE',
            }),
            state: const Value('PENDING'),
            createdAt: performedAt,
          ),
        );
    await first.close();

    final reopened = AppDatabase(NativeDatabase(file));
    final stored = await reopened.select(reopened.localMutations).getSingle();
    expect(stored.requestId, requestId);
    expect(stored.state, 'PENDING');
    expect(
      (jsonDecode(stored.payloadJson) as Map<String, dynamic>)['requestId'],
      requestId,
    );
    await reopened.close();
    await directory.delete(recursive: true);
  });
}
