import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_exception.dart';
import '../data/timeline_models.dart';
import '../timeline_controller.dart';

class TimelinePage extends ConsumerWidget {
  const TimelinePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(timelineControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('照护时间线')),
      body: value.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error is ApiException ? error.message : '时间线加载失败'),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () =>
                    ref.read(timelineControllerProvider.notifier).refresh(),
                icon: const Icon(Icons.refresh),
                label: const Text('重试'),
              ),
            ],
          ),
        ),
        data: (page) => RefreshIndicator(
          onRefresh: () =>
              ref.read(timelineControllerProvider.notifier).refresh(),
          child: page.items.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 180),
                    Icon(Icons.history, size: 48),
                    Center(child: Text('还没有家庭照护记录')),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount:
                      page.items.length + (page.nextCursor == null ? 0 : 1) + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                        child: Text(
                          page.historyScope == 'PERMANENT'
                              ? '家庭版历史永久可读；权益到期不会锁定已有记录。'
                              : '免费家庭显示最近 30 天记录。升级后可永久查看，已有记录不会被删除。',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      );
                    }
                    final itemIndex = index - 1;
                    if (itemIndex == page.items.length) {
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: OutlinedButton(
                          onPressed: () => ref
                              .read(timelineControllerProvider.notifier)
                              .loadMore(),
                          child: const Text('加载更多'),
                        ),
                      );
                    }
                    return _TimelineTile(item: page.items[itemIndex]);
                  },
                ),
        ),
      ),
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({required this.item});
  final TimelineItem item;

  @override
  Widget build(BuildContext context) {
    final text = _actionText(item);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        minVerticalPadding: 12,
        leading: CircleAvatar(child: Icon(_icon(item.action))),
        title: Text(text),
        subtitle: Text(
          DateFormat('MM月dd日 HH:mm').format(item.occurredAt.toLocal()),
        ),
      ),
    );
  }

  String _actionText(TimelineItem item) {
    final actor = item.actor?.nickname ?? '系统';
    final name = item.resourceName ?? '照护事项';
    final action = switch (item.action) {
      'CARE_TASK_COMPLETED' || 'TASK_COMPLETED' => '完成了',
      'CARE_TASK_SKIPPED' => '跳过了',
      'CARE_TASK_OVERRIDDEN' => '修改了本次任务',
      'CARE_TASK_CANCELED' => '取消了本次任务',
      'CARE_RECORD_REVOKED' || 'TASK_COMPLETION_REVOKED' => '撤销了',
      'CARE_RECORD_CORRECTED' => '纠正了',
      'CARE_TASK_EXTRA_EXECUTION_RECORDED' => '额外执行了',
      'CARE_PLAN_CREATED' => '创建了任务',
      'CARE_PLAN_UPDATED' => '修改了任务',
      'PET_CREATED' => '添加了宠物',
      'MEMBERSHIP_CREATED' || 'INVITATION_ACCEPTED' => '加入了家庭',
      _ => '更新了',
    };
    return '$actor$action“$name”';
  }

  IconData _icon(String action) {
    if (action.contains('COMPLETED')) return Icons.check;
    if (action.contains('SKIPPED')) return Icons.skip_next;
    if (action.contains('EXTRA_EXECUTION')) return Icons.replay;
    if (action.contains('REVOKED') || action.contains('CORRECTED')) {
      return Icons.edit_outlined;
    }
    if (action.contains('PET')) return Icons.pets;
    if (action.contains('MEMBER') || action.contains('INVITATION')) {
      return Icons.group_outlined;
    }
    return Icons.event_note_outlined;
  }
}
