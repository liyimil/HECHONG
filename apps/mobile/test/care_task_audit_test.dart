import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/features/today/data/today_models.dart';
import 'package:hepet/features/today/presentation/today_page.dart';
import 'package:hepet/features/today/today_controller.dart';
import 'package:timezone/data/latest.dart' as tz;

class _FakeTodayController extends TodayController {
  _FakeTodayController(this.data);

  final TodayData data;

  @override
  Future<TodayData> build() async => data;
}

void main() {
  setUpAll(tz.initializeTimeZones);

  testWidgets('跨日冲突卡无需当天任务也能显示双方执行时间', (tester) async {
    final data = TodayData(
      householdId: 'home',
      date: '2026-08-06',
      timezone: 'Asia/Shanghai',
      generatedAt: DateTime.utc(2026, 8, 6),
      pets: const [],
      progress: const TodayProgress(completed: 0, total: 0, ratio: 0),
      urgentTasks: const [],
      tasks: const [],
      offlineConflicts: [
        OfflineConflict(
          requestId: 'r',
          taskId: 't',
          code: 'TASK_ALREADY_COMPLETED',
          taskLabel: '团子 · 晚间用药',
          localPerformedAt: DateTime.utc(2026, 8, 5, 15, 59),
          serverRecord: ConflictRecord(
            'corrected',
            '爸爸',
            DateTime.utc(2026, 8, 5, 15, 53),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          todayControllerProvider.overrideWith(
            () => _FakeTodayController(data),
          ),
        ],
        child: const MaterialApp(home: TodayPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('08-05 23:59 离线记录了“团子 · 晚间用药”'), findsOneWidget);
    expect(find.textContaining('爸爸于08-05 23:53完成'), findsOneWidget);
    expect(find.text('以服务端记录为准'), findsOneWidget);
  });

  testWidgets('离线用药确认显示本次剂量、宠物、家庭时间和未同步提示', (tester) async {
    final task = TodayTask(
      id: 'task-1',
      version: 1,
      name: '早间任务',
      taskType: 'MEDICATION',
      riskLevel: 'HIGH',
      medicationSnapshot: const MedicationSnapshot(
        medicationName: '测试药',
        doseValue: '0.25',
        doseUnit: 'TABLET',
        administrationRoute: 'ORAL',
      ),
      status: 'SCHEDULED',
      displayStatus: 'SCHEDULED',
      scheduledStartAt: DateTime.utc(2026, 8, 5),
      scheduledEndAt: DateTime.utc(2026, 8, 5, 1),
      pet: const TaskPetSummary(id: 'pet', name: '团子'),
    );
    final data = TodayData(
      householdId: 'home',
      fromCache: true,
      date: '2026-08-05',
      timezone: 'Asia/Shanghai',
      generatedAt: DateTime.utc(2026, 8, 5),
      pets: const [],
      progress: const TodayProgress(completed: 0, total: 1, ratio: 0),
      urgentTasks: const [],
      tasks: [task],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          todayControllerProvider.overrideWith(
            () => _FakeTodayController(data),
          ),
        ],
        child: const MaterialApp(home: TodayPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('早间任务'));
    await tester.pumpAndSettle();
    expect(find.textContaining('团子 · 08-05 08:00'), findsOneWidget);
    expect(find.textContaining('测试药 · 0.25 片 · 口服'), findsOneWidget);
    expect(find.textContaining('未与家庭同步，家人可能已完成'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('审计记录区分执行人与纠正、撤销操作人', (tester) async {
    tester.view.physicalSize = const Size(640, 1200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final records = <Map<String, dynamic>>[
      {
        'id': 'correction-record',
        'type': 'CORRECTION',
        'validity': 'VALID',
        'performedAt': '2026-08-05T12:20:00.000Z',
        'reasonCode': 'WRONG_TIME',
        'actor': {'id': 'executor', 'nickname': '原执行人'},
      },
      {
        'id': 'revocation-record',
        'type': 'REVOCATION',
        'validity': 'VALID',
        'performedAt': '2026-08-05T12:30:00.000Z',
        'reasonCode': 'NOT_PERFORMED',
        'actor': {'id': 'record-actor', 'nickname': '记录字段操作人'},
      },
    ];
    final auditLogs = <Map<String, dynamic>>[
      {
        'resourceId': 'another-record',
        'action': 'CARE_RECORD_CORRECTED',
        'actor': {'id': 'wrong-manager', 'nickname': '其他管理员'},
      },
      {
        'resourceId': 'correction-record',
        'action': 'CARE_RECORD_CORRECTED',
        'actor': {'id': 'correcting-manager', 'nickname': '纠正管理员'},
      },
      {
        'resourceId': 'correction-record',
        'action': 'CARE_RECORD_REVOKED',
        'actor': {'id': 'wrong-action-manager', 'nickname': '错误动作操作人'},
      },
      {
        'resourceId': 'revocation-record',
        'action': 'CARE_RECORD_REVOKED',
        'actor': {'id': 'revoking-manager', 'nickname': '撤销管理员'},
      },
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: CareTaskAuditRecordList(
              records: records,
              auditLogs: auditLogs,
              timezone: 'Asia/Shanghai',
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('执行人：原执行人'), findsOneWidget);
    expect(find.textContaining('纠正操作人：纠正管理员'), findsOneWidget);
    expect(find.textContaining('撤销操作人：撤销管理员'), findsOneWidget);
    expect(find.textContaining('纠正操作人：原执行人'), findsNothing);
    expect(find.textContaining('记录字段操作人'), findsNothing);
    expect(find.textContaining('其他管理员'), findsNothing);
    expect(find.textContaining('错误动作操作人'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('最近动态明确显示额外执行', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecentActivityCard(
            activity: RecentActivity(
              id: 'audit-log-1',
              action: 'CARE_TASK_EXTRA_EXECUTION_RECORDED',
              resourceType: 'CARE_TASK',
              resourceId: 'task-1',
              occurredAt: DateTime.utc(2026, 8, 5, 12, 30),
              actor: const PersonSummary(id: 'manager-1', nickname: '管理员'),
            ),
            timezone: 'Asia/Shanghai',
          ),
        ),
      ),
    );

    expect(find.textContaining('管理员记录了一次额外执行'), findsOneWidget);
  });

  for (final manager in [true, false]) {
    testWidgets('用药纠正入口遵循家庭角色，额外执行不改变纠正目标：管理员=$manager', (tester) async {
      final primaryRecord = LatestRecordSummary(
        id: 'primary-record',
        type: 'COMPLETION',
        performedAt: DateTime.utc(2026, 8, 5, 12),
        actor: const PersonSummary(id: 'executor', nickname: '原执行人'),
      );
      final latestRecord = LatestRecordSummary(
        id: 'extra-record',
        type: 'EXTRA_EXECUTION',
        performedAt: DateTime.utc(2026, 8, 6, 12),
        actor: const PersonSummary(id: 'extra-executor', nickname: '额外执行人'),
      );
      final task = TodayTask(
        id: 'task-1',
        version: 3,
        name: '晚间用药',
        taskType: 'MEDICATION',
        riskLevel: 'HIGH',
        status: 'COMPLETED',
        displayStatus: 'COMPLETED',
        scheduledStartAt: DateTime.utc(2026, 8, 5, 11),
        scheduledEndAt: DateTime.utc(2026, 8, 5, 13),
        pet: const TaskPetSummary(id: 'pet-1', name: '团子'),
        latestRecord: latestRecord,
        primaryRecord: primaryRecord,
      );
      final data = TodayData(
        householdId: 'household-1',
        date: '2026-08-06',
        timezone: 'Asia/Shanghai',
        generatedAt: DateTime.utc(2026, 8, 6, 13),
        canManageTasks: manager,
        pets: const [],
        progress: const TodayProgress(completed: 1, total: 1, ratio: 1),
        urgentTasks: const [],
        tasks: [task],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayControllerProvider.overrideWith(
              () => _FakeTodayController(data),
            ),
          ],
          child: const MaterialApp(home: TodayPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('额外执行 · 额外执行人'), findsOneWidget);
      await tester.tap(find.text('晚间用药'));
      await tester.pumpAndSettle();
      expect(find.textContaining('最近一次额外执行：额外执行人'), findsOneWidget);
      expect(find.textContaining('未获取本次用药信息'), findsOneWidget);
      if (!manager) {
        expect(find.text('核实后再次执行'), findsNothing);
        expect(find.text('原记录有误'), findsNothing);
        return;
      }
      expect(find.text('核实后再次执行'), findsOneWidget);
      expect(find.text('原记录有误'), findsOneWidget);

      await tester.tap(find.text('原记录有误'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('纠正完成时间'));
      await tester.pumpAndSettle();

      final datePicker = tester.widget<CalendarDatePicker>(
        find.byType(CalendarDatePicker),
      );
      expect(datePicker.initialDate, DateTime(2026, 8, 5));
    });
  }
}
