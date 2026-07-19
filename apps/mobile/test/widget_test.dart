import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/features/today/data/today_models.dart';
import 'package:hepet/features/today/presentation/today_page.dart';

void main() {
  TodayTask task({String status = 'ACTIVE', String riskLevel = 'MEDIUM'}) =>
      TodayTask(
        id: 'task-1',
        version: 1,
        name: riskLevel == 'HIGH' ? '心脏药' : '早餐',
        taskType: riskLevel == 'HIGH' ? 'MEDICATION' : 'FEEDING',
        riskLevel: riskLevel,
        status: status == 'COMPLETED' ? 'COMPLETED' : 'PENDING',
        displayStatus: status,
        scheduledStartAt: DateTime(2026, 7, 18, 8),
        scheduledEndAt: DateTime(2026, 7, 18, 9),
        pet: const TaskPetSummary(id: 'pet-1', name: '团子'),
        latestRecord: status == 'COMPLETED'
            ? LatestRecordSummary(
                id: 'record-1',
                type: 'COMPLETION',
                performedAt: DateTime(2026, 7, 18, 8, 3),
                actor: const PersonSummary(id: 'user-1', nickname: '妈妈'),
              )
            : null,
      );

  Future<void> pumpCard(WidgetTester tester, TodayTask value) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodayTaskCard(task: value, onPressed: () {}),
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

  testWidgets('任务卡点击区域不小于 44pt', (tester) async {
    await pumpCard(tester, task(riskLevel: 'HIGH'));
    final size = tester.getSize(find.byType(InkWell));
    expect(size.height, greaterThanOrEqualTo(44));
    expect(find.byIcon(Icons.medication), findsOneWidget);
  });

  testWidgets('系统字体放大两倍时任务卡仍可读且不溢出', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: TodayTaskCard(
              task: task(status: 'COMPLETED'),
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('妈妈'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
