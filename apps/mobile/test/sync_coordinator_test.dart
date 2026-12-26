import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/api/api_client.dart';
import 'package:hepet/core/auth/session_store.dart';
import 'package:hepet/core/database/app_database.dart';
import 'package:hepet/core/sync/sync_coordinator.dart';
import 'package:hepet/features/today/data/today_repository.dart';
import 'package:mocktail/mocktail.dart';

class _Dio extends Mock implements Dio {}

class _Store extends Mock implements SessionStore {}

void main() {
  const session = Session(
    userId: 'user',
    deviceId: 'device',
    accessToken: 'access',
    refreshToken: 'refresh',
    householdId: 'home',
  );
  late AppDatabase db;
  late _Dio dio;
  late SyncCoordinator sync;
  late List<String> revoked;
  late int refreshed;
  Response<Map<String, dynamic>> changes(
    String cursor, {
    bool more = false,
    bool changed = false,
  }) => Response(
    requestOptions: RequestOptions(),
    data: {
      'nextCursor': cursor,
      'hasMore': more,
      'events': changed ? [{}] : [],
    },
  );
  DioException failure(String code, int status) => DioException(
    requestOptions: RequestOptions(),
    response: Response(
      requestOptions: RequestOptions(),
      statusCode: status,
      data: {
        'error': {'code': code},
      },
    ),
  );
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dio = _Dio();
    when(() => dio.interceptors).thenReturn(Interceptors());
    final api = ApiClient(_Store(), dio: dio);
    revoked = [];
    refreshed = 0;
    sync = SyncCoordinator(
      api: api,
      database: db,
      enableRealtime: false,
      flushPending: TodayRepository(api, db).flushPending,
      onAccessRevoked: revoked.add,
      onDataChanged: () {
        refreshed++;
      },
    );
  });
  tearDown(() async {
    sync.dispose();
    await db.close();
  });
  const path = '/households/home/sync/changes';
  test('断网后没有新动态也会补交已持久化的离线请求', () async {
    await db
        .into(db.localMutations)
        .insert(
          LocalMutationsCompanion.insert(
            requestId: 'r',
            householdId: 'home',
            resourceId: 'task',
            kind: 'COMPLETE_TASK',
            payloadJson: '{"requestId":"r","source":"APP"}',
            createdAt: DateTime.now(),
          ),
        );
    var count = 0;
    when(
      () => dio.get<Map<String, dynamic>>(
        path,
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer((_) async {
      if (++count == 1) {
        throw DioException(
          requestOptions: RequestOptions(),
          type: DioExceptionType.connectionError,
        );
      }
      return changes('0');
    });
    when(
      () => dio.post<Map<String, dynamic>>(
        '/households/home/care-tasks/task/complete',
        data: any(named: 'data'),
      ),
    ).thenAnswer((call) async {
      expect(call.namedArguments[#data], {'requestId': 'r', 'source': 'APP'});
      return Response(
        requestOptions: RequestOptions(),
        data: {
          'task': {'version': 2},
          'record': {'id': 'rec', 'performedAt': '2026-12-24T08:00:00Z'},
        },
      );
    });
    await sync.bind(session);
    expect((await db.select(db.localMutations).getSingle()).state, 'PENDING');
    await sync.retryPending();
    await sync.retryPending();
    expect(count, 2);
    expect((await db.select(db.localMutations).getSingle()).state, 'SYNCED');
    expect(refreshed, 1);
  });

  test('切换家庭后旧请求不能误清新家庭，新家庭独立拉取', () async {
    final started = Completer<void>();
    final lateResponse = Completer<Response<Map<String, dynamic>>>();
    when(
      () => dio.get<Map<String, dynamic>>(
        path,
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer((_) {
      started.complete();
      return lateResponse.future;
    });
    when(
      () => dio.get<Map<String, dynamic>>(
        '/households/next/sync/changes',
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer((_) async => changes('5', changed: true));
    final old = sync.bind(session);
    await started.future;
    await sync.bind(session.copyWith(householdId: 'next'));
    lateResponse.completeError(failure('HOUSEHOLD_NOT_VISIBLE', 404));
    await old;
    expect(revoked, isEmpty);
    expect(await db.readCursor('next'), '5');
    expect(refreshed, 1);
  });

  test('普通404保留家庭，明确撤权后停止拉取', () async {
    var calls = 0;
    when(
      () => dio.get<Map<String, dynamic>>(
        path,
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer((_) async {
      throw failure(++calls == 1 ? 'HTTP_404' : 'HOUSEHOLD_NOT_VISIBLE', 404);
    });
    await sync.bind(session);
    expect(revoked, isEmpty);
    await sync.pull();
    await sync.pull();
    expect(revoked, ['home']);
    expect(calls, 2);
  });

  test('空分页无法推进时改拉快照，不循环请求', () async {
    when(
      () => dio.get<Map<String, dynamic>>(
        path,
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer((_) async => changes('0', more: true));
    when(
      () => dio.get<Map<String, dynamic>>('/households/home/sync/snapshot'),
    ).thenAnswer(
      (_) async =>
          Response(requestOptions: RequestOptions(), data: {'cursor': '9'}),
    );
    await sync.bind(session);
    expect(await db.readCursor('home'), '9');
    expect(refreshed, 1);
  });

  test('分页中断保留原游标，重连能重放第一页变化', () async {
    var calls = 0;
    when(
      () => dio.get<Map<String, dynamic>>(
        path,
        queryParameters: any(named: 'queryParameters'),
      ),
    ).thenAnswer((call) async {
      final after = (call.namedArguments[#queryParameters] as Map)['after'];
      calls++;
      if (after == '0') return changes('1', more: true, changed: true);
      if (calls == 2) throw failure('HTTP_503', 503);
      return changes('2', changed: true);
    });
    await sync.bind(session);
    expect(await db.readCursor('home'), '0');
    await sync.pull();
    expect(await db.readCursor('home'), '2');
    expect(refreshed, 1);
  });
}
