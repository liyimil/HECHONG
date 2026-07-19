import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/notifications/notification_lifecycle.dart';
import '../../auth/auth_providers.dart';
import '../../household/data/household_repository.dart';
import '../../today/today_controller.dart';

class CreatePlanPage extends ConsumerStatefulWidget {
  const CreatePlanPage({super.key});

  @override
  ConsumerState<CreatePlanPage> createState() => _CreatePlanPageState();
}

class _CreatePlanPageState extends ConsumerState<CreatePlanPage> {
  final name = TextEditingController(text: '早餐');
  final medicationName = TextEditingController();
  final dose = TextEditingController(text: '1');
  String? petId;
  String taskType = 'FEEDING';
  String doseUnit = 'TABLET';
  String scheduleType = 'DAILY_FIXED';
  String assignmentMode = 'EVERYONE';
  String? assigneeUserId;
  String? backupAssigneeUserId;
  Set<String> candidateUserIds = {};
  Set<int> weekdays = {DateTime.now().weekday};
  int dayOfMonth = DateTime.now().day;
  DateTime onceDate = DateTime.now();
  DateTime? endDate;
  List<HouseholdMember>? members;
  bool loadingMembers = false;
  TimeOfDay time = const TimeOfDay(hour: 8, minute: 0);
  int windowMinutes = 60;
  int upcomingReminderMinutes = 5;
  int overdueReminderMinutes = 15;
  int escalationReminderMinutes = 30;
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    medicationName.dispose();
    dose.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final selectedPet = petId;
    if (selectedPet == null || name.text.trim().isEmpty) {
      return message('请选择宠物并填写任务名称');
    }
    if (taskType == 'MEDICATION' &&
        (medicationName.text.trim().isEmpty || dose.text.trim().isEmpty)) {
      return message('请填写药物名称和剂量');
    }
    if (scheduleType == 'WEEKLY' && weekdays.isEmpty) {
      return message('请至少选择一个执行日');
    }
    if (assignmentMode == 'SINGLE' && assigneeUserId == null) {
      return message('请选择任务负责人');
    }
    if (assignmentMode == 'ANY_OF' && candidateUserIds.isEmpty) {
      return message('请至少选择一名候选负责人');
    }
    if (assignmentMode == 'PRIMARY_BACKUP' &&
        (assigneeUserId == null ||
            backupAssigneeUserId == null ||
            assigneeUserId == backupAssigneeUserId)) {
      return message('请选择不同的主负责人和备用负责人');
    }
    setState(() => busy = true);
    try {
      final session = await ref.read(sessionProvider.future);
      final householdId = session!.householdId!;
      final repository = ref.read(householdRepositoryProvider);
      String? medicationVersionId;
      if (taskType == 'MEDICATION') {
        medicationVersionId = await repository.createMedication(
          householdId: householdId,
          petId: selectedPet,
          name: medicationName.text.trim(),
          doseValue: dose.text.trim(),
          doseUnit: doseUnit,
        );
      }
      await repository.createPlan(
        householdId: householdId,
        petId: selectedPet,
        name: name.text.trim(),
        taskType: taskType,
        riskLevel: taskType == 'MEDICATION'
            ? 'HIGH'
            : taskType == 'FEEDING'
            ? 'MEDIUM'
            : 'LOW',
        localTime:
            '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
        scheduleType: scheduleType,
        weekdays: scheduleType == 'WEEKLY' ? (weekdays.toList()..sort()) : null,
        dayOfMonth: scheduleType == 'MONTHLY' ? dayOfMonth : null,
        startDate: scheduleType == 'ONCE' ? onceDate : DateTime.now(),
        endDate: scheduleType == 'ONCE' ? null : endDate,
        assignmentMode: assignmentMode,
        assigneeUserId: assignmentMode == 'SINGLE' ? assigneeUserId : null,
        assigneeUserIds: switch (assignmentMode) {
          'SINGLE' => [assigneeUserId!],
          'ANY_OF' => candidateUserIds.toList(),
          'PRIMARY_BACKUP' => [assigneeUserId!, backupAssigneeUserId!],
          _ => const <String>[],
        },
        windowMinutes: windowMinutes,
        upcomingReminderMinutes: upcomingReminderMinutes,
        overdueReminderMinutes: overdueReminderMinutes,
        escalationReminderMinutes: escalationReminderMinutes,
        medicationVersionId: medicationVersionId,
      );
      unawaited(
        ref
            .read(analyticsProvider)
            .record('CARE_PLAN_CREATED', householdId: householdId),
      );
      await ref
          .read(notificationCoordinatorProvider)
          .enableAndRequestPermission();
      ref.invalidate(todayControllerProvider);
      if (mounted) context.pop();
    } on ApiException catch (error) {
      message(error.message);
    } catch (_) {
      message('保存失败，请稍后重试');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));

  Future<void> loadMembers() async {
    if (members != null || loadingMembers) return;
    setState(() => loadingMembers = true);
    try {
      final session = await ref.read(sessionProvider.future);
      final householdId = session?.householdId;
      if (householdId == null) return;
      final loaded = await ref
          .read(householdRepositoryProvider)
          .listMembers(householdId);
      if (!mounted) return;
      setState(() {
        members = loaded;
        assigneeUserId ??= loaded.firstOrNull?.userId;
        backupAssigneeUserId ??= loaded.skip(1).firstOrNull?.userId;
        if (candidateUserIds.isEmpty && loaded.isNotEmpty) {
          candidateUserIds = {loaded.first.userId};
        }
      });
    } on ApiException catch (error) {
      message(error.message);
    } finally {
      if (mounted) setState(() => loadingMembers = false);
    }
  }

  String formatDate(DateTime date) =>
      '${date.year}年${date.month.toString().padLeft(2, '0')}月${date.day.toString().padLeft(2, '0')}日';

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayControllerProvider).value;
    final pets = today?.pets ?? const [];
    petId ??= pets.isEmpty ? null : pets.first.id;
    return Scaffold(
      appBar: AppBar(title: const Text('新建任务计划')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DropdownButtonFormField<String>(
            initialValue: petId,
            decoration: const InputDecoration(labelText: '宠物'),
            items: pets
                .map(
                  (pet) =>
                      DropdownMenuItem(value: pet.id, child: Text(pet.name)),
                )
                .toList(),
            onChanged: busy ? null : (value) => setState(() => petId = value),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: taskType,
            decoration: const InputDecoration(labelText: '任务类型'),
            items: const [
              DropdownMenuItem(value: 'FEEDING', child: Text('喂食')),
              DropdownMenuItem(value: 'WATER', child: Text('换水')),
              DropdownMenuItem(value: 'WALK', child: Text('遛狗')),
              DropdownMenuItem(value: 'LITTER', child: Text('清理猫砂')),
              DropdownMenuItem(value: 'MEDICATION', child: Text('喂药（高风险）')),
            ],
            onChanged: busy
                ? null
                : (value) => setState(() {
                    taskType = value!;
                    name.text = switch (taskType) {
                      'FEEDING' => '早餐',
                      'WATER' => '换水',
                      'WALK' => '遛狗',
                      'LITTER' => '清理猫砂',
                      _ => '喂药',
                    };
                  }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            decoration: const InputDecoration(labelText: '任务名称'),
          ),
          if (taskType == 'MEDICATION') ...[
            const SizedBox(height: 12),
            TextField(
              controller: medicationName,
              decoration: const InputDecoration(labelText: '药物名称'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: dose,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: '每次剂量'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: doseUnit,
                    decoration: const InputDecoration(labelText: '单位'),
                    items: const [
                      DropdownMenuItem(value: 'TABLET', child: Text('片')),
                      DropdownMenuItem(value: 'CAPSULE', child: Text('粒')),
                      DropdownMenuItem(value: 'ML', child: Text('毫升')),
                      DropdownMenuItem(value: 'MG', child: Text('毫克')),
                      DropdownMenuItem(value: 'DROP', child: Text('滴')),
                    ],
                    onChanged: (value) => setState(() => doseUnit = value!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const ListTile(
              leading: Icon(Icons.warning_amber),
              title: Text('用药任务默认阻止重复完成'),
              subtitle: Text('保存后剂量版本不可覆盖，历史任务保留当时的剂量快照。'),
            ),
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: scheduleType,
            decoration: const InputDecoration(labelText: '执行周期'),
            items: const [
              DropdownMenuItem(value: 'DAILY_FIXED', child: Text('每天')),
              DropdownMenuItem(value: 'WEEKLY', child: Text('每周指定日期')),
              DropdownMenuItem(value: 'MONTHLY', child: Text('每月指定日期')),
              DropdownMenuItem(value: 'ONCE', child: Text('仅执行一次')),
            ],
            onChanged: busy
                ? null
                : (value) => setState(() => scheduleType = value!),
          ),
          if (scheduleType == 'WEEKLY') ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final entry in const {
                  1: '周一',
                  2: '周二',
                  3: '周三',
                  4: '周四',
                  5: '周五',
                  6: '周六',
                  7: '周日',
                }.entries)
                  FilterChip(
                    label: Text(entry.value),
                    selected: weekdays.contains(entry.key),
                    onSelected: busy
                        ? null
                        : (selected) => setState(() {
                            if (selected) {
                              weekdays.add(entry.key);
                            } else {
                              weekdays.remove(entry.key);
                            }
                          }),
                  ),
              ],
            ),
          ],
          if (scheduleType == 'MONTHLY') ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: dayOfMonth,
              decoration: const InputDecoration(labelText: '每月执行日'),
              items: [
                for (var day = 1; day <= 31; day++)
                  DropdownMenuItem(value: day, child: Text('$day 日')),
              ],
              onChanged: busy
                  ? null
                  : (value) => setState(() => dayOfMonth = value!),
            ),
          ],
          if (scheduleType == 'ONCE') ...[
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.event_outlined),
              title: const Text('执行日期'),
              subtitle: Text(formatDate(onceDate)),
              onTap: busy
                  ? null
                  : () async {
                      final selected = await showDatePicker(
                        context: context,
                        initialDate: onceDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(
                          const Duration(days: 3650),
                        ),
                      );
                      if (selected != null) {
                        setState(() => onceDate = selected);
                      }
                    },
            ),
          ],
          if (scheduleType != 'ONCE') ...[
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.event_busy_outlined),
              title: const Text('结束日期（可选）'),
              subtitle: Text(endDate == null ? '长期执行' : formatDate(endDate!)),
              trailing: endDate == null
                  ? null
                  : IconButton(
                      tooltip: '清除结束日期',
                      onPressed: busy
                          ? null
                          : () => setState(() => endDate = null),
                      icon: const Icon(Icons.clear),
                    ),
              onTap: busy
                  ? null
                  : () async {
                      final selected = await showDatePicker(
                        context: context,
                        initialDate:
                            endDate ??
                            DateTime.now().add(const Duration(days: 30)),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(
                          const Duration(days: 3650),
                        ),
                      );
                      if (selected != null) setState(() => endDate = selected);
                    },
            ),
          ],
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.schedule),
            title: const Text('执行时间'),
            subtitle: Text(time.format(context)),
            onTap: busy
                ? null
                : () async {
                    final selected = await showTimePicker(
                      context: context,
                      initialTime: time,
                    );
                    if (selected != null) setState(() => time = selected);
                  },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: windowMinutes,
            decoration: const InputDecoration(labelText: '完成时间窗口'),
            items: const [
              DropdownMenuItem(value: 30, child: Text('30 分钟')),
              DropdownMenuItem(value: 60, child: Text('1 小时')),
              DropdownMenuItem(value: 120, child: Text('2 小时')),
            ],
            onChanged: (value) => setState(() => windowMinutes = value!),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: assignmentMode,
            decoration: const InputDecoration(labelText: '负责人'),
            items: const [
              DropdownMenuItem(value: 'EVERYONE', child: Text('全体成员均可完成')),
              DropdownMenuItem(value: 'SINGLE', child: Text('指定一人负责')),
              DropdownMenuItem(value: 'ANY_OF', child: Text('多人候选，任意一人完成')),
              DropdownMenuItem(
                value: 'PRIMARY_BACKUP',
                child: Text('主负责人和备用负责人'),
              ),
            ],
            onChanged: busy
                ? null
                : (value) async {
                    setState(() => assignmentMode = value!);
                    if (value != 'EVERYONE') await loadMembers();
                  },
          ),
          if (assignmentMode == 'SINGLE') ...[
            const SizedBox(height: 12),
            if (loadingMembers)
              const LinearProgressIndicator()
            else
              DropdownButtonFormField<String>(
                key: ValueKey(members?.length ?? 0),
                initialValue: assigneeUserId,
                decoration: const InputDecoration(labelText: '指定成员'),
                items: (members ?? const <HouseholdMember>[])
                    .map(
                      (member) => DropdownMenuItem(
                        value: member.userId,
                        child: Text('${member.nickname} · ${member.role}'),
                      ),
                    )
                    .toList(),
                onChanged: busy
                    ? null
                    : (value) => setState(() => assigneeUserId = value),
              ),
          ],
          if (assignmentMode == 'ANY_OF') ...[
            const SizedBox(height: 12),
            if (loadingMembers)
              const LinearProgressIndicator()
            else
              InputDecorator(
                decoration: const InputDecoration(labelText: '候选负责人'),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final member in members ?? const <HouseholdMember>[])
                      FilterChip(
                        label: Text(member.nickname),
                        selected: candidateUserIds.contains(member.userId),
                        onSelected: busy
                            ? null
                            : (selected) => setState(() {
                                if (selected) {
                                  candidateUserIds.add(member.userId);
                                } else {
                                  candidateUserIds.remove(member.userId);
                                }
                              }),
                      ),
                  ],
                ),
              ),
          ],
          if (assignmentMode == 'PRIMARY_BACKUP') ...[
            const SizedBox(height: 12),
            if (loadingMembers)
              const LinearProgressIndicator()
            else ...[
              DropdownButtonFormField<String>(
                initialValue: assigneeUserId,
                decoration: const InputDecoration(labelText: '主负责人'),
                items: (members ?? const <HouseholdMember>[])
                    .map(
                      (member) => DropdownMenuItem(
                        value: member.userId,
                        child: Text(member.nickname),
                      ),
                    )
                    .toList(),
                onChanged: busy
                    ? null
                    : (value) => setState(() => assigneeUserId = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: backupAssigneeUserId,
                decoration: const InputDecoration(labelText: '备用负责人'),
                items: (members ?? const <HouseholdMember>[])
                    .map(
                      (member) => DropdownMenuItem(
                        value: member.userId,
                        child: Text(member.nickname),
                      ),
                    )
                    .toList(),
                onChanged: busy
                    ? null
                    : (value) => setState(() => backupAssigneeUserId = value),
              ),
            ],
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: upcomingReminderMinutes,
            decoration: const InputDecoration(labelText: '提前提醒'),
            items: const [
              DropdownMenuItem(value: 0, child: Text('到点提醒')),
              DropdownMenuItem(value: 5, child: Text('提前 5 分钟')),
              DropdownMenuItem(value: 10, child: Text('提前 10 分钟')),
              DropdownMenuItem(value: 15, child: Text('提前 15 分钟')),
              DropdownMenuItem(value: 30, child: Text('提前 30 分钟')),
            ],
            onChanged: busy
                ? null
                : (value) => setState(() => upcomingReminderMinutes = value!),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: overdueReminderMinutes,
            decoration: const InputDecoration(labelText: '逾期后再次提醒'),
            items: const [
              DropdownMenuItem(value: 0, child: Text('立即提醒')),
              DropdownMenuItem(value: 15, child: Text('15 分钟后')),
              DropdownMenuItem(value: 30, child: Text('30 分钟后')),
              DropdownMenuItem(value: 60, child: Text('1 小时后')),
            ],
            onChanged: busy
                ? null
                : (value) => setState(() => overdueReminderMinutes = value!),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: escalationReminderMinutes,
            decoration: const InputDecoration(labelText: '升级管理员提醒'),
            items: const [
              DropdownMenuItem(value: 15, child: Text('逾期 15 分钟')),
              DropdownMenuItem(value: 30, child: Text('逾期 30 分钟')),
              DropdownMenuItem(value: 60, child: Text('逾期 1 小时')),
              DropdownMenuItem(value: 120, child: Text('逾期 2 小时')),
            ],
            onChanged: busy
                ? null
                : (value) => setState(() => escalationReminderMinutes = value!),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: busy || pets.isEmpty ? null : save,
            icon: busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: const Text('保存任务计划'),
          ),
        ],
      ),
    );
  }
}
