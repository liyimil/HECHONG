import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../auth/auth_providers.dart';
import '../../household/data/household_repository.dart';
import '../../today/today_controller.dart';

final carePlansProvider = FutureProvider<List<CarePlanDetail>>((ref) async {
  final session = await ref.watch(sessionProvider.future);
  return ref
      .watch(householdRepositoryProvider)
      .listPlans(session!.householdId!);
});

class ManagePlansPage extends ConsumerStatefulWidget {
  const ManagePlansPage({super.key});

  @override
  ConsumerState<ManagePlansPage> createState() => _ManagePlansPageState();
}

class _ManagePlansPageState extends ConsumerState<ManagePlansPage> {
  final Set<String> _busyPlanIds = {};

  Future<String> _householdId() async =>
      (await ref.read(sessionProvider.future))!.householdId!;

  Future<void> _createPlan() async {
    await context.push('/plans/new');
    ref.invalidate(carePlansProvider);
  }

  Future<void> _togglePlan(CarePlanDetail plan) async {
    final action = plan.paused ? '恢复' : '暂停';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$action${plan.name}？'),
        content: Text(
          plan.paused
              ? '恢复后会重新生成未来尚未执行的任务，历史记录不会改变。'
              : '暂停后未来尚未执行的任务将从班表移除，历史记录不会改变。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('确认$action'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _runUpdate(
      plan,
      (repository, householdId) =>
          repository.updatePlan(householdId, plan, paused: !plan.paused),
      successMessage: '计划已$action',
    );
  }

  Future<void> _editPlan(CarePlanDetail plan) async {
    final change = await showDialog<PlanEditValue>(
      context: context,
      builder: (context) => PlanEditDialog(plan: plan),
    );
    if (change == null) return;
    await _runUpdate(
      plan,
      (repository, householdId) => repository.updatePlan(
        householdId,
        plan,
        name: change.name,
        localTime: change.localTime,
        windowMinutes: change.windowMinutes,
        upcomingReminderMinutes: change.upcomingReminderMinutes,
        overdueReminderMinutes: change.overdueReminderMinutes,
        escalationReminderMinutes: change.escalationReminderMinutes,
      ),
      successMessage: '计划已更新',
    );
  }

  Future<void> _runUpdate(
    CarePlanDetail plan,
    Future<void> Function(HouseholdRepository repository, String householdId)
    update, {
    required String successMessage,
  }) async {
    setState(() => _busyPlanIds.add(plan.id));
    try {
      await update(ref.read(householdRepositoryProvider), await _householdId());
      ref.invalidate(carePlansProvider);
      ref.invalidate(todayControllerProvider);
      if (mounted) _message(successMessage);
    } on ApiException catch (error) {
      if (mounted) _message(error.message);
    } finally {
      if (mounted) setState(() => _busyPlanIds.remove(plan.id));
    }
  }

  void _message(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));

  @override
  Widget build(BuildContext context) {
    final plans = ref.watch(carePlansProvider);
    final pets = ref.watch(todayControllerProvider).value?.pets ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: const Text('任务计划'),
        actions: [
          IconButton(
            tooltip: '新建任务计划',
            onPressed: _createPlan,
            icon: const Icon(Icons.add_task),
          ),
        ],
      ),
      body: plans.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: FilledButton.icon(
            onPressed: () => ref.invalidate(carePlansProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('重新加载'),
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: FilledButton.icon(
                onPressed: _createPlan,
                icon: const Icon(Icons.add_task),
                label: const Text('新建任务计划'),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(carePlansProvider.future),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final plan = items[index];
                final petName = pets
                    .where((pet) => pet.id == plan.petId)
                    .firstOrNull
                    ?.name;
                return CarePlanCard(
                  plan: plan,
                  petName: petName,
                  busy: _busyPlanIds.contains(plan.id),
                  onEdit: () => _editPlan(plan),
                  onTogglePaused: () => _togglePlan(plan),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class CarePlanCard extends StatelessWidget {
  const CarePlanCard({
    required this.plan,
    required this.onEdit,
    required this.onTogglePaused,
    this.petName,
    this.busy = false,
    super.key,
  });

  final CarePlanDetail plan;
  final String? petName;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onTogglePaused;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(_taskIcon(plan.taskType)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (plan.paused) ...[
                        const SizedBox(height: 6),
                        const Chip(
                          avatar: Icon(Icons.pause_circle_outline, size: 18),
                          label: Text('已暂停'),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 36, top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      ?petName,
                      _scheduleLabel(plan.scheduleType),
                      plan.localTime,
                      '${plan.windowMinutes}分钟窗口',
                    ].join(' · '),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '提前${plan.upcomingReminderMinutes}分钟 · '
                    '逾期${plan.overdueReminderMinutes}分钟再次提醒',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: busy
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: '编辑计划',
                          onPressed: onEdit,
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: plan.paused ? '恢复计划' : '暂停计划',
                          onPressed: onTogglePaused,
                          icon: Icon(
                            plan.paused ? Icons.play_arrow : Icons.pause,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class PlanEditValue {
  const PlanEditValue({
    required this.name,
    required this.localTime,
    required this.windowMinutes,
    required this.upcomingReminderMinutes,
    required this.overdueReminderMinutes,
    required this.escalationReminderMinutes,
  });

  final String name;
  final String localTime;
  final int windowMinutes;
  final int upcomingReminderMinutes;
  final int overdueReminderMinutes;
  final int escalationReminderMinutes;
}

class PlanEditDialog extends StatefulWidget {
  const PlanEditDialog({required this.plan, super.key});

  final CarePlanDetail plan;

  @override
  State<PlanEditDialog> createState() => _PlanEditDialogState();
}

class _PlanEditDialogState extends State<PlanEditDialog> {
  late final TextEditingController _name;
  late TimeOfDay _time;
  late int _windowMinutes;
  late int _upcomingReminderMinutes;
  late int _overdueReminderMinutes;
  late int _escalationReminderMinutes;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.plan.name);
    final parts = widget.plan.localTime.split(':').map(int.parse).toList();
    _time = TimeOfDay(hour: parts[0], minute: parts[1]);
    _windowMinutes = widget.plan.windowMinutes;
    _upcomingReminderMinutes = widget.plan.upcomingReminderMinutes;
    _overdueReminderMinutes = widget.plan.overdueReminderMinutes;
    _escalationReminderMinutes = widget.plan.escalationReminderMinutes;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('编辑任务计划'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: '任务名称'),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: const Text('执行时间'),
              subtitle: Text(_time.format(context)),
              onTap: () async {
                final selected = await showTimePicker(
                  context: context,
                  initialTime: _time,
                );
                if (selected != null) setState(() => _time = selected);
              },
            ),
            _minutesField(
              label: '完成时间窗口',
              value: _windowMinutes,
              values: const [30, 60, 120],
              onChanged: (value) => setState(() => _windowMinutes = value),
            ),
            _minutesField(
              label: '提前提醒',
              value: _upcomingReminderMinutes,
              values: const [0, 5, 10, 15, 30],
              onChanged: (value) =>
                  setState(() => _upcomingReminderMinutes = value),
            ),
            _minutesField(
              label: '逾期后再次提醒',
              value: _overdueReminderMinutes,
              values: const [0, 15, 30, 60],
              onChanged: (value) =>
                  setState(() => _overdueReminderMinutes = value),
            ),
            _minutesField(
              label: '升级管理员提醒',
              value: _escalationReminderMinutes,
              values: const [15, 30, 60, 120],
              onChanged: (value) =>
                  setState(() => _escalationReminderMinutes = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            final trimmedName = _name.text.trim();
            if (trimmedName.isEmpty) return;
            Navigator.pop(
              context,
              PlanEditValue(
                name: trimmedName,
                localTime:
                    '${_time.hour.toString().padLeft(2, '0')}:'
                    '${_time.minute.toString().padLeft(2, '0')}',
                windowMinutes: _windowMinutes,
                upcomingReminderMinutes: _upcomingReminderMinutes,
                overdueReminderMinutes: _overdueReminderMinutes,
                escalationReminderMinutes: _escalationReminderMinutes,
              ),
            );
          },
          child: const Text('保存'),
        ),
      ],
    );
  }

  Widget _minutesField({
    required String label,
    required int value,
    required List<int> values,
    required ValueChanged<int> onChanged,
  }) {
    final availableValues = {...values, value}.toList()..sort();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: DropdownButtonFormField<int>(
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: availableValues
            .map(
              (minutes) => DropdownMenuItem(
                value: minutes,
                child: Text(minutes == 0 ? '立即' : '$minutes 分钟'),
              ),
            )
            .toList(),
        onChanged: (next) {
          if (next != null) onChanged(next);
        },
      ),
    );
  }
}

IconData _taskIcon(String taskType) => switch (taskType) {
  'MEDICATION' => Icons.medication,
  'WALK' => Icons.directions_walk,
  'WATER' => Icons.water_drop_outlined,
  'LITTER' => Icons.cleaning_services_outlined,
  _ => Icons.restaurant_outlined,
};

String _scheduleLabel(String scheduleType) => switch (scheduleType) {
  'WEEKLY' => '每周',
  'MONTHLY' => '每月',
  'ONCE' => '单次',
  _ => '每天',
};
