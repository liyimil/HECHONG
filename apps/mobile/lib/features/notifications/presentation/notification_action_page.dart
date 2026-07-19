import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/notifications/notification_coordinator.dart';
import '../../../core/notifications/notification_lifecycle.dart';

class NotificationActionPage extends ConsumerStatefulWidget {
  const NotificationActionPage({
    required this.action,
    required this.householdId,
    required this.notificationId,
    required this.taskId,
    required this.taskVersion,
    required this.requiresConfirmation,
    super.key,
  });

  final String? action;
  final String? householdId;
  final String? notificationId;
  final String? taskId;
  final int? taskVersion;
  final bool requiresConfirmation;

  @override
  ConsumerState<NotificationActionPage> createState() =>
      _NotificationActionPageState();
}

class _NotificationActionPageState
    extends ConsumerState<NotificationActionPage> {
  NotificationActionResult? result;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => run());
  }

  Future<void> run() async {
    final value = await ref
        .read(notificationCoordinatorProvider)
        .performAction(
          action: widget.action ?? '',
          householdId: widget.householdId,
          notificationId: widget.notificationId,
          taskId: widget.taskId,
          taskVersion: widget.taskVersion,
          requiresConfirmation: widget.requiresConfirmation,
          navigate: false,
        );
    if (mounted) setState(() => result = value);
  }

  @override
  Widget build(BuildContext context) {
    final value = result;
    return Scaffold(
      appBar: AppBar(title: const Text('处理照护提醒')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: value == null
              ? const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('正在核对家庭最新状态…'),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_icon(value.outcome), size: 56),
                    const SizedBox(height: 16),
                    Text(
                      _title(value.outcome),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 10),
                    Text(value.message, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () {
                        final suffix = widget.taskId == null
                            ? ''
                            : '?taskId=${Uri.encodeQueryComponent(widget.taskId!)}';
                        context.go('/today$suffix');
                      },
                      icon: const Icon(Icons.today_outlined),
                      label: Text(
                        value.outcome ==
                                NotificationActionOutcome.confirmationRequired
                            ? '进入应用确认'
                            : '查看今日班表',
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  IconData _icon(NotificationActionOutcome outcome) => switch (outcome) {
    NotificationActionOutcome.completed => Icons.check_circle_outline,
    NotificationActionOutcome.snoozed => Icons.snooze,
    NotificationActionOutcome.confirmationRequired =>
      Icons.warning_amber_rounded,
    NotificationActionOutcome.failed => Icons.sync_problem,
  };

  String _title(NotificationActionOutcome outcome) => switch (outcome) {
    NotificationActionOutcome.completed => '已完成',
    NotificationActionOutcome.snoozed => '已稍后提醒',
    NotificationActionOutcome.confirmationRequired => '需要应用内确认',
    NotificationActionOutcome.failed => '未能完成操作',
  };
}
