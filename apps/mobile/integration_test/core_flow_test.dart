import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hepet/app/app.dart';
import 'package:hepet/app/router.dart';
import 'package:hepet/core/api/api_client.dart';
import 'package:hepet/core/auth/session_store.dart';
import 'package:hepet/core/database/app_database.dart';
import 'package:hepet/core/providers.dart';
import 'package:hepet/core/sync/sync_coordinator.dart';
import 'package:hepet/core/sync/sync_lifecycle.dart';
import 'package:integration_test/integration_test.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz_time;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(tz.initializeTimeZones);

  testWidgets('创建计划后可完成并纠正任务再发起邀请', (tester) async {
    final harness = await _Harness.start(tester);
    addTearDown(harness.dispose);

    expect(find.text('创建第一个班表'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '团子');
    await tester.tap(find.text('创建并进入今日班表'));
    await _pumpUntil(tester, find.byKey(const ValueKey('urgent-task-1')));

    expect(harness.backend.householdCreated, isTrue);
    expect(harness.backend.petCreated, isTrue);
    expect(harness.backend.planCreated, isTrue);
    expect(find.text('今日班表'), findsOneWidget);
    expect(find.textContaining('团子'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('urgent-task-1')));
    await _pumpUntil(tester, find.text('今天已完成 1/1'));

    expect(harness.backend.taskCompleted, isTrue);
    expect(find.text('今天已完成 1/1'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('all-task-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('原记录有误'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('纠正完成时间'));
    await tester.pumpAndSettle();
    final householdToday = tz_time.TZDateTime.now(
      tz_time.getLocation('Asia/Shanghai'),
    );
    if (householdToday.day == 1) {
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('${householdToday.day}').last);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认纠正'));
    await _pumpUntil(tester, find.textContaining('完成时间已纠正'));

    expect(harness.backend.taskCorrected, isTrue);
    expect(harness.backend.correctionPayload?['expectedTaskVersion'], 2);
    expect(harness.backend.correctionPayload?['reasonCode'], 'WRONG_TIME');
    expect(harness.backend.correctionPayload?['source'], 'APP');
    final correctedAt = DateTime.parse(
      harness.backend.correctionPayload!['performedAt'] as String,
    );
    final correctedLocal = tz_time.TZDateTime.from(
      correctedAt,
      tz_time.getLocation('Asia/Shanghai'),
    );
    expect(correctedLocal.year, householdToday.year);
    expect(correctedLocal.month, householdToday.month);
    expect(correctedLocal.day, householdToday.day);
    expect(correctedAt, isNot(harness.backend.completionPerformedAt));
    expect(correctedAt.isAfter(DateTime.now().toUtc()), isFalse);
    expect(find.text('今天已完成 1/1'), findsOneWidget);

    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('邀请家庭成员'));
    await tester.pumpAndSettle();

    expect(harness.backend.invitationCreated, isTrue);
    expect(find.textContaining('家庭码：123456'), findsOneWidget);
  });

  testWidgets('受邀成员预览家庭后确认加入并直接进入今日页', (tester) async {
    final harness = await _Harness.start(tester, existingHousehold: true);
    addTearDown(harness.dispose);

    harness.router.go('/join?code=123456');
    await _pumpUntil(tester, find.text('确认加入'));

    expect(find.text('团子之家'), findsOneWidget);
    expect(find.text('团子'), findsOneWidget);
    expect(find.text('确认加入'), findsOneWidget);

    await tester.tap(find.text('确认加入'));
    await _pumpUntil(tester, find.text('今天已完成 0/1'));

    expect(harness.backend.invitationAccepted, isTrue);
    expect(harness.store.value?.householdId, 'household-1');
    expect(find.text('今日班表'), findsOneWidget);
    expect(find.text('今天已完成 0/1'), findsOneWidget);
  });
}

Future<void> _pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsWidgets);
}

class _Harness {
  _Harness({
    required this.backend,
    required this.store,
    required this.database,
    required this.container,
  });

  final _FakeBackend backend;
  final _MemorySessionStore store;
  final AppDatabase database;
  final ProviderContainer container;

  GoRouter get router => container.read(routerProvider);

  static Future<_Harness> start(
    WidgetTester tester, {
    bool existingHousehold = false,
  }) async {
    final backend = _FakeBackend(existingHousehold: existingHousehold);
    final store = _MemorySessionStore(
      const Session(
        userId: 'user-1',
        deviceId: 'device-1',
        accessToken: 'access-token',
        refreshToken: 'refresh-token',
      ),
    );
    final database = AppDatabase(NativeDatabase.memory());
    final dio = Dio(BaseOptions(baseUrl: 'https://integration.hepet.test/v1'));
    final api = ApiClient(store, dio: dio);
    api.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) => handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: backend.handle(options),
          ),
        ),
      ),
    );
    final sync = _NoopSyncCoordinator(api, database);
    final container = ProviderContainer(
      overrides: [
        sessionStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(api),
        databaseProvider.overrideWithValue(database),
        syncCoordinatorProvider.overrideWithValue(sync),
      ],
    );
    final harness = _Harness(
      backend: backend,
      store: store,
      database: database,
      container: container,
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const HepetApp()),
    );
    await tester.pumpAndSettle();
    return harness;
  }

  Future<void> dispose() async {
    container.dispose();
    await database.close();
  }
}

class _MemorySessionStore extends SessionStore {
  _MemorySessionStore(this.value);

  Session? value;
  bool privacyAccepted = false;
  bool pushEnabled = false;

  @override
  Future<Session?> read() async => value;

  @override
  Future<void> write(Session session) async => value = session;

  @override
  Future<void> clear() async => value = null;

  @override
  Future<void> acceptPrivacyPolicy() async => privacyAccepted = true;

  @override
  Future<bool> hasPrivacyConsent() async => privacyAccepted;

  @override
  Future<void> withdrawPrivacyPolicy() async => privacyAccepted = false;

  @override
  Future<void> setPushEnabled(bool value) async => pushEnabled = value;

  @override
  Future<bool> isPushEnabled() async => pushEnabled;
}

class _NoopSyncCoordinator extends SyncCoordinator {
  _NoopSyncCoordinator(ApiClient api, AppDatabase database)
    : super(
        api: api,
        database: database,
        onDataChanged: () {},
        flushPending: (_) async {},
        onAccessRevoked: (_) {},
      );

  @override
  Future<void> bind(Session? session) async {}

  @override
  Future<void> pull() async {}

  @override
  void dispose() {}
}

class _FakeBackend {
  _FakeBackend({required bool existingHousehold})
    : planCreated = existingHousehold,
      petCreated = existingHousehold;

  bool householdCreated = false;
  bool petCreated;
  bool planCreated;
  bool taskCompleted = false;
  bool taskCorrected = false;
  Map<String, dynamic>? correctionPayload;
  DateTime? completionPerformedAt;
  bool invitationCreated = false;
  bool invitationAccepted = false;

  Object? handle(RequestOptions request) {
    final method = request.method.toUpperCase();
    final path = request.path;

    if (method == 'POST' && path == '/households') {
      householdCreated = true;
      return {'id': 'household-1'};
    }
    if (method == 'POST' && path == '/households/household-1/pets') {
      petCreated = true;
      return {'id': 'pet-1'};
    }
    if (method == 'POST' && path == '/households/household-1/care-plans') {
      planCreated = true;
      return {'id': 'plan-1'};
    }
    if (method == 'GET' && path == '/households/household-1/today') {
      return _today();
    }
    if (method == 'POST' && path.endsWith('/care-tasks/task-1/complete')) {
      taskCompleted = true;
      completionPerformedAt = DateTime.now().toUtc().subtract(
        const Duration(days: 1),
      );
      return {
        'task': {'id': 'task-1', 'version': 2, 'status': 'COMPLETED'},
        'record': {
          'id': 'record-1',
          'type': 'COMPLETION',
          'performedAt': completionPerformedAt!.toIso8601String(),
          'actorUserId': 'user-1',
        },
      };
    }
    if (method == 'POST' && path.endsWith('/care-records/record-1/correct')) {
      taskCorrected = true;
      correctionPayload = (request.data! as Map).cast<String, dynamic>();
      return {
        'task': {'id': 'task-1', 'version': 3, 'status': 'COMPLETED'},
        'originalRecord': {'id': 'record-1', 'validity': 'SUPERSEDED'},
        'appendedRecord': {
          'id': 'record-2',
          'type': 'CORRECTION',
          'validity': 'VALID',
          'replacesRecordId': 'record-1',
          'performedAt': correctionPayload!['performedAt'],
          'reasonCode': 'WRONG_TIME',
        },
      };
    }
    if (method == 'POST' && path == '/households/household-1/invitations') {
      invitationCreated = true;
      return {'token': 'integration-token', 'code': '123456'};
    }
    if (method == 'GET' && path == '/invitations/preview') {
      return {
        'household': {'id': 'household-1', 'name': '团子之家'},
        'pets': [
          {'id': 'pet-1', 'name': '团子', 'species': 'CAT'},
        ],
        'role': 'MEMBER',
      };
    }
    if (method == 'POST' && path == '/invitations/accept') {
      invitationAccepted = true;
      return {'householdId': 'household-1'};
    }
    if (method == 'GET' && path == '/households/household-1/members') {
      return [
        {
          'role': 'CREATOR',
          'version': 1,
          'user': {'id': 'user-1', 'nickname': '测试用户'},
        },
      ];
    }
    if (method == 'GET' &&
        path == '/households/household-1/notification-preferences') {
      return <Object?>[];
    }
    if (method == 'GET' && path == '/auth/identities') {
      return {'phone': true, 'providers': <String>[]};
    }
    if (method == 'GET' && path == '/auth/oauth/config') {
      return {'wechat': false, 'apple': false};
    }
    if (method == 'POST' && path == '/telemetry/events') {
      return <String, Object?>{};
    }

    throw StateError('Unhandled integration request: $method $path');
  }

  Map<String, Object?> _today() {
    final now = DateTime.now().toUtc();
    final task = {
      'id': 'task-1',
      'version': taskCorrected ? 3 : (taskCompleted ? 2 : 1),
      'name': '早餐',
      'taskType': 'FEEDING',
      'riskLevel': 'MEDIUM',
      'status': taskCompleted ? 'COMPLETED' : 'PENDING',
      'displayStatus': taskCompleted ? 'COMPLETED' : 'ACTIVE',
      'scheduledStartAt': now
          .subtract(const Duration(minutes: 5))
          .toIso8601String(),
      'scheduledEndAt': now.add(const Duration(minutes: 55)).toIso8601String(),
      'pet': {'id': 'pet-1', 'name': '团子'},
      'assignmentMode': 'EVERYONE',
      'assigneeCount': 0,
      if (taskCompleted)
        'latestRecord': {
          'id': taskCorrected ? 'record-2' : 'record-1',
          'type': taskCorrected ? 'CORRECTION' : 'COMPLETION',
          'performedAt': taskCorrected
              ? correctionPayload!['performedAt']
              : completionPerformedAt!.toIso8601String(),
          'actor': {'id': 'user-1', 'nickname': '测试用户'},
        },
      if (taskCompleted)
        'primaryRecord': {
          'id': taskCorrected ? 'record-2' : 'record-1',
          'type': taskCorrected ? 'CORRECTION' : 'COMPLETION',
          'performedAt': taskCorrected
              ? correctionPayload!['performedAt']
              : completionPerformedAt!.toIso8601String(),
          'actor': {'id': 'user-1', 'nickname': '测试用户'},
        },
    };
    return {
      'householdId': 'household-1',
      'canManageTasks': true,
      'date': now.toIso8601String().substring(0, 10),
      'timezone': 'Asia/Shanghai',
      'generatedAt': now.toIso8601String(),
      'pets': [
        {'id': 'pet-1', 'name': '团子', 'species': 'CAT'},
      ],
      'selectedPetId': null,
      'progress': {
        'completed': taskCompleted ? 1 : 0,
        'total': 1,
        'ratio': taskCompleted ? 1.0 : 0.0,
      },
      'urgentTasks': taskCompleted ? <Object?>[] : [task],
      'tasks': [task],
      'recentActivity': null,
    };
  }
}
