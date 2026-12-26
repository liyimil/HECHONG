import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/features/today/data/today_models.dart';
import 'package:hepet/features/today/presentation/today_page.dart';
import 'package:hepet/features/household/data/household_repository.dart';
import 'package:hepet/features/plans/presentation/manage_plans_page.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  setUpAll(tz.initializeTimeZones);

  TodayTask task({String status = 'ACTIVE', String riskLevel = 'MEDIUM'}) =>
      TodayTask(
        id: 'task-1',
        version: 1,
        name: riskLevel == 'HIGH' ? '心脏药' : '早餐',
        taskType: riskLevel == 'HIGH' ? 'MEDICATION' : 'FEEDING',
        riskLevel: riskLevel,
        status: status == 'COMPLETED' ? 'COMPLETED' : 'PENDING',
        displayStatus: status,
        scheduledStartAt: DateTime.utc(2026, 7, 18),
        scheduledEndAt: DateTime.utc(2026, 7, 18, 1),
        pet: const TaskPetSummary(id: 'pet-1', name: '团子'),
        latestRecord: status == 'COMPLETED'
            ? LatestRecordSummary(
                id: 'record-1',
                type: 'COMPLETION',
                performedAt: DateTime.utc(2026, 7, 18, 0, 3),
                actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
              )
            : null,
      );

  Future<void> pumpCard(WidgetTester tester, TodayTask value) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodayTaskCard(
            task: value,
            timezone: 'Asia/Shanghai',
            onPressed: () {},
          ),
        ),
      ),
    );
  }

  testWidgets('任务卡同时用文字和图标表达状态', (tester) async {
    await pumpCard(tester, task(status: 'OVERDUE'));
    expect(find.text('已逾期'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });

  testWidgets('已完成卡显示执行人和时间', (tester) async {
    await pumpCard(tester, task(status: 'COMPLETED'));
    expect(find.textContaining('妈妈'), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('待同步用药不显示已完成标志', (tester) async {
    await pumpCard(
      tester,
      task(status: 'COMPLETED', riskLevel: 'HIGH').copyWith(pendingSync: true),
    );
    expect(find.text('待同步'), findsOneWidget);
    expect(find.text('未与家庭同步'), findsOneWidget);
    expect(find.text('已完成'), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsNothing);
  });

  testWidgets('任务卡点击区域不小于 44pt', (tester) async {
    await pumpCard(tester, task(riskLevel: 'HIGH'));
    final size = tester.getSize(find.byType(InkWell));
    expect(size.height, greaterThanOrEqualTo(44));
    expect(find.byIcon(Icons.medication), findsOneWidget);
  });

  testWidgets('任务卡按家庭时区而不是设备时区显示计划时间', (tester) async {
    await pumpCard(tester, task());
    expect(find.textContaining('08:00–09:00'), findsOneWidget);
  });

  testWidgets('未完成任务可以从更多菜单跳过本次', (tester) async {
    var skipped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodayTaskCard(
            task: task(),
            timezone: 'Asia/Shanghai',
            onPressed: () {},
            onSkip: () => skipped = true,
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('更多任务操作'));
    await tester.pumpAndSettle();
    expect(find.text('调整本次时间'), findsNothing);
    expect(find.text('取消本次任务'), findsNothing);
    await tester.tap(find.text('跳过本次'));
    await tester.pumpAndSettle();

    expect(skipped, isTrue);
  });

  testWidgets('管理菜单区分本次改期与取消', (tester) async {
    final choices = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodayTaskCard(
            task: task(),
            timezone: 'Asia/Shanghai',
            onPressed: () {},
            onSkip: () {},
            onManage: choices.add,
          ),
        ),
      ),
    );
    for (final label in ['调整本次时间', '取消本次任务']) {
      await tester.tap(find.byTooltip('更多任务操作'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(choices, [false, true]);
  });

  testWidgets('终态任务不再显示跳过入口', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodayTaskCard(
            task: task(status: 'COMPLETED'),
            timezone: 'Asia/Shanghai',
            onPressed: () {},
            onSkip: () {},
          ),
        ),
      ),
    );

    expect(find.byTooltip('更多任务操作'), findsNothing);
  });

  testWidgets('系统字体放大两倍时任务卡仍可读且不溢出', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: TodayTaskCard(
              task: task(status: 'COMPLETED'),
              timezone: 'Asia/Shanghai',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('妈妈'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('已暂停计划显示状态并提供恢复入口', (tester) async {
    var resumed = false;
    const plan = CarePlanDetail(
      id: 'plan-1',
      petId: 'pet-1',
      name: '早餐',
      taskType: 'FEEDING',
      scheduleType: 'DAILY_FIXED',
      localTime: '08:00',
      windowMinutes: 60,
      upcomingReminderMinutes: 5,
      overdueReminderMinutes: 15,
      escalationReminderMinutes: 30,
      paused: true,
      version: 2,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CarePlanCard(
            plan: plan,
            petName: '团子',
            onEdit: () {},
            onTogglePaused: () => resumed = true,
          ),
        ),
      ),
    );

    expect(find.text('已暂停'), findsOneWidget);
    expect(find.textContaining('团子 · 每天 · 08:00'), findsOneWidget);
    await tester.tap(find.byTooltip('恢复计划'));
    expect(resumed, isTrue);
  });

  testWidgets('窄屏大字体下计划卡不溢出', (tester) async {
    tester.view.physicalSize = const Size(640, 1200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const plan = CarePlanDetail(
      id: 'plan-1',
      petId: 'pet-1',
      name: '每天早上的营养早餐计划',
      taskType: 'FEEDING',
      scheduleType: 'DAILY_FIXED',
      localTime: '08:00',
      windowMinutes: 60,
      upcomingReminderMinutes: 5,
      overdueReminderMinutes: 15,
      escalationReminderMinutes: 30,
      paused: true,
      version: 2,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: CarePlanCard(
              plan: plan,
              petName: '团子',
              onEdit: () {},
              onTogglePaused: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('营养早餐'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
