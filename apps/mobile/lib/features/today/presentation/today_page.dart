import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/api/api_exception.dart';
import '../../../core/time/household_time.dart';
import '../data/today_models.dart';
import '../today_controller.dart';

String _medicationLabel(TodayTask task) {
  final snapshot = task.medicationSnapshot;
  if (snapshot == null) return '未获取本次用药信息，请先与家人核实药名和剂量。';
  final unit = switch (snapshot.doseUnit) {
    'MG' => '毫克',
    'ML' => '毫升',
    'TABLET' => '片',
    'CAPSULE' => '粒（胶囊）',
    'DROP' => '滴',
    _ => '（单位待核实）',
  };
  final route = switch (snapshot.administrationRoute) {
    'ORAL' => '口服',
    'TOPICAL' => '外用',
    'INJECTION' => '注射',
    _ => '给药方式待核实',
  };
  return '${snapshot.medicationName} · ${snapshot.doseValue} $unit · $route';
}

String _highRiskDetails(TodayTask task, String timezone) =>
    '${task.pet.name} · ${formatHouseholdTime(task.scheduledStartAt, timezone, pattern: "MM-dd HH:mm")}\n'
    '${_medicationLabel(task)}';

class TodayPage extends ConsumerWidget {
  const TodayPage({this.highlightedTaskId, super.key});

  final String? highlightedTaskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(todayControllerProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('今日班表'),
        actions: [
          IconButton(
            tooltip: '管理任务计划',
            onPressed: () => context.push('/plans'),
            icon: const Icon(Icons.event_note_outlined),
          ),
          IconButton(
            tooltip: '新建任务计划',
            onPressed: () => context.push('/plans/new'),
            icon: const Icon(Icons.add_task),
          ),
        ],
      ),
      body: value.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ErrorState(
          error: error,
          onRetry: () => ref.read(todayControllerProvider.notifier).refresh(),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.read(todayControllerProvider.notifier).refresh(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (data.fromCache)
                const ListTile(
                  leading: Icon(Icons.cloud_off_outlined),
                  title: Text('当前显示本地缓存，未与家庭同步'),
                  subtitle: Text('家人可能已完成任务，请先核实，避免重复执行。'),
                ),
              if (highlightedTaskId != null)
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.notifications_active_outlined),
                    title: Text('已从提醒打开对应任务'),
                    subtitle: Text('请以当前服务端状态为准；高风险任务仍需在应用内确认。'),
                  ),
                ),
              for (final conflict in data.offlineConflicts)
                _OfflineConflictCard(
                  conflict: conflict,
                  timezone: data.timezone,
                  task: data.tasks
                      .where((task) => task.id == conflict.taskId)
                      .firstOrNull,
                  onAcceptServer: () => ref
                      .read(todayControllerProvider.notifier)
                      .dismissConflict(conflict),
                ),
              _ProgressCard(progress: data.progress),
              if (data.pets.length > 1) ...[
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('全部'),
                        selected: data.selectedPetId == null,
                        onSelected: (_) => ref
                            .read(todayControllerProvider.notifier)
                            .selectPet(null),
                      ),
                      const SizedBox(width: 8),
                      for (final pet in data.pets) ...[
                        ChoiceChip(
                          avatar: const Icon(Icons.pets, size: 18),
                          label: Text(pet.name),
                          selected: data.selectedPetId == pet.id,
                          onSelected: (_) => ref
                              .read(todayControllerProvider.notifier)
                              .selectPet(pet.id),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ],
              if (data.urgentTasks.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text('现在需要处理', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                for (final task in data.urgentTasks)
                  TodayTaskCard(
                    key: ValueKey('urgent-${task.id}'),
                    task: task,
                    timezone: data.timezone,
                    onPressed: () =>
                        _handleTask(context, ref, task, data.timezone),
                    onSkip: () => _handleSkip(context, ref, task),
                    onManage: data.canManageTasks
                        ? (cancel) => _manageOccurrence(
                            context,
                            ref,
                            task,
                            data.timezone,
                            cancel,
                          )
                        : null,
                  ),
              ],
              const SizedBox(height: 20),
              Text('今日全部任务', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              if (data.tasks.isEmpty)
                const _EmptyState()
              else
                for (final task in data.tasks)
                  TodayTaskCard(
                    key: ValueKey('all-${task.id}'),
                    task: task,
                    timezone: data.timezone,
                    onPressed: () =>
                        _handleTask(context, ref, task, data.timezone),
                    onSkip: () => _handleSkip(context, ref, task),
                    onManage: data.canManageTasks
                        ? (cancel) => _manageOccurrence(
                            context,
                            ref,
                            task,
                            data.timezone,
                            cancel,
                          )
                        : null,
                  ),
              if (data.recentActivity != null) ...[
                const SizedBox(height: 12),
                RecentActivityCard(
                  activity: data.recentActivity!,
                  timezone: data.timezone,
                ),
              ],
              const SizedBox(height: 12),
              Text(
                '最后更新：${formatHouseholdTime(data.generatedAt, data.timezone)}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleTask(
    BuildContext context,
    WidgetRef ref,
    TodayTask task,
    String timezone,
  ) async {
    if (task.pendingSync) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('本次记录待同步，请先与家人核实，避免重复执行。')));
      return;
    }
    if (task.status == 'COMPLETED') {
      await _handleCompletedTask(context, ref, task, timezone);
      return;
    }
    if (task.status == 'SKIPPED' || task.status == 'CANCELED') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(task.status == 'SKIPPED' ? '本次任务已跳过' : '本次任务已取消'),
        ),
      );
      return;
    }
    if (task.riskLevel == 'HIGH') {
      final cached = ref.read(todayControllerProvider).requireValue.fromCache;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.medication_outlined),
          title: Text('确认完成“${task.name}”？'),
          scrollable: true,
          content: Text(
            '${_highRiskDetails(task, timezone)}\n\n'
            '${cached ? "未与家庭同步，家人可能已完成。请先联系家人核实。" : "请核对本次用药信息，避免重复用药。"}'
            '\n仅在实际执行后确认记录。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认已执行'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    try {
      final result = await ref
          .read(todayControllerProvider.notifier)
          .complete(task);
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final mayUndo =
          result.queued ||
          task.riskLevel != 'HIGH' ||
          ref.read(todayControllerProvider).value?.canManageTasks == true;
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(
            result.queued
                ? '已离线记录，联网后自动同步'
                : mayUndo
                ? '已完成 ${task.name}'
                : '已完成 ${task.name}，如有误请联系家庭管理员',
          ),
          action: !mayUndo
              ? null
              : SnackBarAction(
                  label: result.queued ? '取消补交' : '撤销',
                  onPressed: () async {
                    try {
                      await ref
                          .read(todayControllerProvider.notifier)
                          .undo(task, result);
                      if (result.queued && context.mounted) {
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('已取消本机补交。原请求可能已被接收，请联网核实家庭记录。'),
                          ),
                        );
                      }
                    } catch (error) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              error is ApiException &&
                                      error.code == 'QUICK_UNDO_NOT_ALLOWED'
                                  ? error.message
                                  : '撤销失败，请刷新后核实家庭记录',
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
        ),
      );
    } on ApiException catch (error) {
      if (error.code == 'TASK_ALREADY_COMPLETED' && context.mounted) {
        final record = ConflictRecord.parse(error.details);
        final detail = record == null
            ? '家人已完成本次任务。'
            : '已由${record.actorName}于${formatHouseholdTime(record.performedAt, timezone, pattern: "MM-dd HH:mm")}完成。';
        await showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('本次任务已完成'),
            scrollable: true,
            content: Text(
              '${task.pet.name} · ${task.name}\n$detail\n'
              '${task.riskLevel == "HIGH" ? "请先与家人核实，避免重复用药。" : "没有新增重复记录。"}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('知道了'),
              ),
            ],
          ),
        );
        if (context.mounted) {
          await ref.read(todayControllerProvider.notifier).refresh();
        }
        return;
      }
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _manageOccurrence(
    BuildContext context,
    WidgetRef ref,
    TodayTask task,
    String timezone,
    bool cancel,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final local = tz.TZDateTime.from(
      task.scheduledStartAt,
      tz.getLocation(timezone),
    );
    DateTime? start;
    if (!cancel) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(local),
        helpText: '本次开始时间（$timezone）',
      );
      if (!context.mounted || time == null) return;
      start = householdWallTimeToUtc(
        date: local,
        hour: time.hour,
        minute: time.minute,
        timezone: timezone,
      );
      if (isSameHouseholdMinute(start, task.scheduledStartAt, timezone)) return;
      if (start.isBefore(DateTime.now())) {
        messenger.showSnackBar(const SnackBar(content: Text('请选择今天尚未到达的时间')));
        return;
      }
    }
    final end = start?.add(
      task.scheduledEndAt.difference(task.scheduledStartAt),
    );
    final description = start == null
        ? '取消后将停止本次提醒。'
        : '调整为 ${formatHouseholdTime(start, timezone, pattern: 'MM-dd HH:mm')} 至 ${formatHouseholdTime(end!, timezone, pattern: 'MM-dd HH:mm')}。';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('${task.pet.name} · ${task.name}'),
        content: Text('$description\n仅对本次任务生效，后续计划照常执行。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('返回'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(cancel ? '确认取消本次' : '确认调整'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(todayControllerProvider.notifier)
          .updateOccurrence(task, cancel: cancel, start: start);
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(cancel ? '本次任务已取消' : '本次时间已调整')),
        );
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              error.code == 'TASK_NOT_EDITABLE'
                  ? '任务已变化或已有记录，请核对最新状态'
                  : error.message,
            ),
          ),
        );
      }
    }
  }

  Future<void> _handleSkip(
    BuildContext context,
    WidgetRef ref,
    TodayTask task,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('跳过“${task.name}”本次任务？'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text('只跳过本次任务，不会暂停或修改后续计划；原因会保留在家庭时间线。'),
          ),
          for (final option in const [
            ('NOT_NEEDED', '本次不需要'),
            ('PET_UNAVAILABLE', '宠物暂时不在'),
            ('VET_INSTRUCTION', '遵照兽医明确指示'),
            ('OTHER', '其他原因'),
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, option.$1),
              child: Text(option.$2),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (reason == null || !context.mounted) return;
    try {
      await ref
          .read(todayControllerProvider.notifier)
          .skip(task, reasonCode: reason);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('本次任务已跳过')));
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _handleCompletedTask(
    BuildContext context,
    WidgetRef ref,
    TodayTask task,
    String timezone,
  ) async {
    final displayRecord = task.latestRecord;
    final canManage =
        ref.read(todayControllerProvider).value?.canManageTasks == true;
    final primaryRecord = task.primaryRecord;
    final detail = displayRecord == null
        ? '该任务已经完成。'
        : displayRecord.type == 'EXTRA_EXECUTION'
        ? '最近一次额外执行：${displayRecord.actor.nickname} · ${formatHouseholdTime(displayRecord.performedAt, timezone)}。'
        : '已由${displayRecord.actor.nickname}于${formatHouseholdTime(displayRecord.performedAt, timezone)}完成。';
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          task.riskLevel == 'HIGH'
              ? Icons.warning_amber_rounded
              : Icons.info_outline,
        ),
        title: const Text('任务已完成'),
        scrollable: true,
        content: Text(switch (task.riskLevel) {
          'HIGH' =>
            '${_highRiskDetails(task, timezone)}\n$detail\n\n重复用药可能存在风险。只有管理员核实原因后才能新增额外执行记录。',
          'MEDIUM' => '$detail\n\n再次执行可能造成重复喂食或重复护理，请核实后填写原因。',
          _ => '$detail\n\n如确实再次执行，可单独追加一条记录，原记录会继续保留。',
        }),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'audit'),
            child: const Text('查看审计'),
          ),
          if (primaryRecord != null && canManage)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'record_issue'),
              child: const Text('原记录有误'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('只是查看'),
          ),
          if (task.riskLevel == 'LOW' || canManage)
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'extra'),
              child: Text(task.riskLevel == 'HIGH' ? '核实后再次执行' : '再次记录'),
            ),
        ],
      ),
    );
    if (!context.mounted || action == null) return;
    if (action == 'audit') {
      await _showAudit(context, ref, task, timezone);
      return;
    }
    if (action == 'record_issue') {
      final resolution = await _selectRecordIssueResolution(context);
      if (resolution == null || !context.mounted) return;
      if (resolution == 'correct_time') {
        final recordToCorrect = primaryRecord!;
        final correctedAt = await _selectCorrectedTime(
          context,
          recordToCorrect.performedAt,
          timezone,
        );
        if (correctedAt == null || !context.mounted) return;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('确认纠正完成时间？'),
            content: Text(
              '原时间：${formatHouseholdTime(recordToCorrect.performedAt, timezone, pattern: 'MM-dd HH:mm')}\n'
              '新时间：${formatHouseholdTime(correctedAt, timezone, pattern: 'MM-dd HH:mm')}\n\n'
              '仅家庭创建者或管理员可以操作。原记录会保留在审计链中。',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('确认纠正'),
              ),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) return;
        await _runCompletedMutation(
          context,
          () => ref
              .read(todayControllerProvider.notifier)
              .correctCompletionTime(task, performedAt: correctedAt),
          successMessage: '完成时间已纠正，原记录仍保留在审计链中',
        );
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('撤销原完成记录？'),
          content: const Text('仅家庭创建者或管理员可以操作。撤销会重新打开本次任务，并在审计记录中永久保留操作痕迹。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('确认撤销'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      await _runCompletedMutation(
        context,
        () => ref.read(todayControllerProvider.notifier).revokeCompletion(task),
        successMessage: '原完成记录已撤销',
      );
      return;
    }
    final reason = await _selectExtraReason(context, task.riskLevel);
    if (reason == null || !context.mounted) return;
    await _runCompletedMutation(
      context,
      () => ref
          .read(todayControllerProvider.notifier)
          .recordExtraExecution(task, reasonCode: reason),
      successMessage: '额外执行已单独记录，原记录未被覆盖',
    );
  }

  Future<String?> _selectExtraReason(BuildContext context, String riskLevel) =>
      showDialog<String>(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: Text(riskLevel == 'HIGH' ? '确认实际再次执行的原因' : '选择再次记录原因'),
          children: [
            if (riskLevel == 'HIGH')
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Text('高风险和中风险任务需要家庭管理员确认；本操作不会修改第一次完成记录。'),
              ),
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(dialogContext, 'ACTUALLY_REPEATED'),
              child: const ListTile(
                leading: Icon(Icons.replay),
                title: Text('实际确实再次执行'),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, 'VET_INSTRUCTION'),
              child: const ListTile(
                leading: Icon(Icons.medical_information_outlined),
                title: Text('遵照兽医明确指示'),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, 'OTHER'),
              child: const ListTile(
                leading: Icon(Icons.more_horiz),
                title: Text('其他已核实原因'),
              ),
            ),
          ],
        ),
      );

  Future<String?> _selectRecordIssueResolution(BuildContext context) =>
      showDialog<String>(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: const Text('如何处理错误记录？'),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text('纠正会保留任务完成状态；撤销会重新打开本次任务。两种操作都会永久保留审计痕迹。'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, 'correct_time'),
              child: const ListTile(
                leading: Icon(Icons.edit_calendar_outlined),
                title: Text('纠正完成时间'),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, 'revoke'),
              child: const ListTile(
                leading: Icon(Icons.undo),
                title: Text('撤销原完成记录'),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消'),
            ),
          ],
        ),
      );

  Future<DateTime?> _selectCorrectedTime(
    BuildContext context,
    DateTime original,
    String timezone,
  ) async {
    final location = tz.getLocation(timezone);
    final localOriginal = tz.TZDateTime.from(original, location);
    final localNow = tz.TZDateTime.now(location);
    final initialDate = DateTime(
      localOriginal.year,
      localOriginal.month,
      localOriginal.day,
    );
    final today = DateTime(localNow.year, localNow.month, localNow.day);
    final defaultFirstDate = DateTime(
      localNow.year - 1,
      localNow.month,
      localNow.day,
    );
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: initialDate.isBefore(defaultFirstDate)
          ? initialDate
          : defaultFirstDate,
      lastDate: initialDate.isAfter(today) ? initialDate : today,
      helpText: '选择实际完成日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (selectedDate == null || !context.mounted) return null;
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: localOriginal.hour,
        minute: localOriginal.minute,
      ),
      helpText: '选择实际完成时间',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (selectedTime == null) return null;
    final correctedAt = householdWallTimeToUtc(
      date: selectedDate,
      hour: selectedTime.hour,
      minute: selectedTime.minute,
      timezone: timezone,
    );
    if (correctedAt.isAfter(DateTime.now().toUtc())) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('完成时间不能晚于当前时间')));
      }
      return null;
    }
    if (isSameHouseholdMinute(correctedAt, original, timezone)) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('请选择与原记录不同的完成时间')));
      }
      return null;
    }
    return correctedAt;
  }

  Future<void> _runCompletedMutation(
    BuildContext context,
    Future<void> Function() operation, {
    required String successMessage,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await operation();
      if (messenger.mounted) {
        messenger.removeCurrentSnackBar();
        messenger.showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } on ApiException catch (error) {
      if (messenger.mounted) {
        messenger.removeCurrentSnackBar();
        messenger.showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _showAudit(
    BuildContext context,
    WidgetRef ref,
    TodayTask task,
    String timezone,
  ) async {
    try {
      final result = await ref
          .read(todayControllerProvider.notifier)
          .audit(task);
      if (!context.mounted) return;
      final taskData = result['task']! as Map<String, dynamic>;
      final records = (taskData['records']! as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final auditLogs = (result['auditLogs']! as List<dynamic>)
          .cast<Map<String, dynamic>>();
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: FractionallySizedBox(
            heightFactor: 0.75,
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.history),
                  title: Text('任务审计记录'),
                  subtitle: Text('完成、撤销、纠正和额外执行按时间保留'),
                ),
                const Divider(height: 1),
                Expanded(
                  child: CareTaskAuditRecordList(
                    records: records,
                    auditLogs: auditLogs,
                    timezone: timezone,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }
}

class CareTaskAuditRecordList extends StatelessWidget {
  const CareTaskAuditRecordList({
    required this.records,
    required this.auditLogs,
    required this.timezone,
    super.key,
  });

  final List<Map<String, dynamic>> records;
  final List<Map<String, dynamic>> auditLogs;
  final String timezone;

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) return const Center(child: Text('暂无记录'));
    return ListView.builder(
      itemCount: records.length,
      itemBuilder: (context, index) {
        final record = records[index];
        final type = record['type'] as String;
        final actor = record['actor'] as Map<String, dynamic>?;
        final performedAt = DateTime.parse(record['performedAt'] as String);
        final details = <String>[
          if (type != 'REVOCATION') '执行人：${actor?['nickname'] ?? '家庭成员'}',
          '${type == 'REVOCATION' ? '撤销' : '执行'}时间：${formatHouseholdTime(performedAt, timezone, pattern: 'MM-dd HH:mm')}',
          if (_operationLabel(type) case final label?)
            '$label：${_operationActorName(record, type)}',
          if (record['reasonCode'] case final reasonCode?) '原因：$reasonCode',
        ];
        return ListTile(
          leading: Icon(_recordIcon(type)),
          title: Text(_recordTitle(type)),
          subtitle: Text(details.join('\n')),
          trailing: Text(_validityLabel(record['validity'] as String)),
        );
      },
    );
  }

  String _operationActorName(Map<String, dynamic> record, String type) {
    final expectedAction = switch (type) {
      'CORRECTION' => 'CARE_RECORD_CORRECTED',
      'REVOCATION' => 'CARE_RECORD_REVOKED',
      _ => null,
    };
    for (final log in auditLogs.reversed) {
      if (log['resourceId'] == record['id'] &&
          log['action'] == expectedAction) {
        final actor = log['actor'] as Map<String, dynamic>?;
        return actor?['nickname'] as String? ?? '未知成员';
      }
    }
    return '未知成员';
  }

  String? _operationLabel(String type) => switch (type) {
    'CORRECTION' => '纠正操作人',
    'REVOCATION' => '撤销操作人',
    _ => null,
  };

  IconData _recordIcon(String type) => switch (type) {
    'COMPLETION' => Icons.check_circle_outline,
    'REVOCATION' => Icons.undo,
    'CORRECTION' => Icons.edit_outlined,
    'EXTRA_EXECUTION' => Icons.replay_circle_filled_outlined,
    _ => Icons.history,
  };

  String _recordTitle(String type) => switch (type) {
    'COMPLETION' => '完成任务',
    'REVOCATION' => '撤销记录',
    'CORRECTION' => '纠正记录',
    'EXTRA_EXECUTION' => '额外执行',
    _ => type,
  };

  String _validityLabel(String value) => switch (value) {
    'VALID' => '有效',
    'REVOKED' => '已撤销',
    'SUPERSEDED' => '已纠正',
    _ => value,
  };
}

class RecentActivityCard extends StatelessWidget {
  const RecentActivityCard({
    required this.activity,
    required this.timezone,
    super.key,
  });
  final RecentActivity activity;
  final String timezone;

  @override
  Widget build(BuildContext context) {
    final actor = activity.actor?.nickname ?? '系统';
    final action = switch (activity.action) {
      'CARE_TASK_COMPLETED' => '完成了一项照护任务',
      'CARE_TASK_OVERRIDDEN' => '修改了本次任务',
      'CARE_TASK_CANCELED' => '取消了本次任务',
      'CARE_RECORD_REVOKED' => '撤销了一条完成记录',
      'CARE_RECORD_CORRECTED' => '纠正了一条完成记录',
      'CARE_TASK_EXTRA_EXECUTION_RECORDED' => '记录了一次额外执行',
      'CARE_PLAN_CREATED' => '创建了任务计划',
      'CARE_PLAN_UPDATED' => '修改了任务计划',
      'INVITATION_ACCEPTED' => '加入了家庭',
      _ => '更新了家庭照护状态',
    };
    return Card(
      child: ListTile(
        leading: const Icon(Icons.history),
        title: const Text('最近家庭动态'),
        subtitle: Text(
          '$actor$action · ${formatHouseholdTime(activity.occurredAt, timezone)}',
        ),
      ),
    );
  }
}

class _OfflineConflictCard extends StatelessWidget {
  const _OfflineConflictCard({
    required this.conflict,
    required this.timezone,
    required this.task,
    required this.onAcceptServer,
  });

  final OfflineConflict conflict;
  final String timezone;
  final TodayTask? task;
  final Future<void> Function() onAcceptServer;

  @override
  Widget build(BuildContext context) {
    final duplicate = conflict.code == 'TASK_ALREADY_COMPLETED';
    final primary = task?.primaryRecord;
    final serverRecord =
        conflict.serverRecord ??
        (primary == null
            ? null
            : ConflictRecord(
                primary.id,
                primary.actor.nickname,
                primary.performedAt,
              ));
    final label =
        conflict.taskLabel ??
        (task == null ? '任务' : '${task!.pet.name} · ${task!.name}');
    return Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.sync_problem),
                const SizedBox(width: 8),
                Expanded(child: Text(duplicate ? '离线记录与家庭状态冲突' : '离线记录未提交成功')),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '你在 ${formatHouseholdTime(conflict.localPerformedAt, timezone, pattern: "MM-dd HH:mm")} 离线记录了“$label”。',
            ),
            if (duplicate && serverRecord != null)
              Text(
                '同步时家庭记录：${serverRecord.actorName}于${formatHouseholdTime(serverRecord.performedAt, timezone, pattern: "MM-dd HH:mm")}完成。',
              ),
            const SizedBox(height: 8),
            Text(
              duplicate
                  ? '本地记录不会自动变成第二次有效执行；如确实再次用药，请联系家庭管理员核实并走额外执行流程。'
                  : '请先和家人核实实际执行情况，再刷新班表。不要因提交失败而重复执行。',
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: onAcceptServer,
                child: Text(duplicate ? '以服务端记录为准' : '我已核实'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TodayTaskCard extends StatelessWidget {
  const TodayTaskCard({
    required this.task,
    required this.timezone,
    required this.onPressed,
    this.onSkip,
    this.onManage,
    super.key,
  });

  final TodayTask task;
  final String timezone;
  final VoidCallback onPressed;
  final VoidCallback? onSkip;
  final ValueChanged<bool>? onManage;

  @override
  Widget build(BuildContext context) {
    final status = task.pendingSync ? '待同步' : _status(task);
    final completed = task.status == 'COMPLETED';
    final responsibility = switch (task.assignmentMode) {
      'SINGLE' =>
        task.assignee == null ? '指定负责人' : '负责人 ${task.assignee!.nickname}',
      'ANY_OF' => '${task.assigneeCount} 名候选负责人',
      'PRIMARY_BACKUP' =>
        task.assignee == null
            ? '主负责人和备用负责人'
            : '主负责人 ${task.assignee!.nickname} · 含备用',
      _ => '全体成员均可完成',
    };
    final subtitle = completed && task.latestRecord != null
        ? '${task.latestRecord!.type == 'EXTRA_EXECUTION' ? '额外执行 · ' : ''}'
              '${task.latestRecord!.actor.nickname} · '
              '${formatHouseholdTime(task.latestRecord!.performedAt, timezone)}'
        : '${task.pet.name} · ${formatHouseholdTime(task.scheduledStartAt, timezone)}–${formatHouseholdTime(task.scheduledEndAt, timezone)}\n$responsibility';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label: '${task.name}，$status，$subtitle',
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    child: Icon(
                      task.riskLevel == 'HIGH' ? Icons.medication : Icons.pets,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (task.pendingSync)
                          const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Row(
                              children: [
                                Icon(Icons.cloud_upload_outlined, size: 16),
                                SizedBox(width: 4),
                                Flexible(child: Text('未与家庭同步')),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    children: [
                      Icon(
                        task.pendingSync
                            ? Icons.cloud_upload_outlined
                            : completed
                            ? Icons.check_circle
                            : _statusIcon(task.displayStatus),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        status,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                  if (onSkip != null &&
                      !const [
                        'COMPLETED',
                        'SKIPPED',
                        'CANCELED',
                      ].contains(task.status))
                    PopupMenuButton<String>(
                      tooltip: '更多任务操作',
                      onSelected: (value) {
                        if (value == 'skip') onSkip!();
                        if (value == 'move' || value == 'cancel') {
                          onManage?.call(value == 'cancel');
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: 'skip', child: Text('跳过本次')),
                        if (onManage != null && !task.pendingSync) ...const [
                          PopupMenuItem(value: 'move', child: Text('调整本次时间')),
                          PopupMenuItem(value: 'cancel', child: Text('取消本次任务')),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _status(TodayTask task) => switch (task.displayStatus) {
    'COMPLETED' => '已完成',
    'ACTIVE' => '进行中',
    'OVERDUE' => '已逾期',
    'SKIPPED' => '已跳过',
    'CANCELED' => '已取消',
    _ => '待完成',
  };

  static IconData _statusIcon(String status) => switch (status) {
    'ACTIVE' => Icons.play_circle_outline,
    'OVERDUE' => Icons.error_outline,
    'SKIPPED' => Icons.skip_next,
    'CANCELED' => Icons.cancel_outlined,
    _ => Icons.schedule,
  };
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.progress});
  final TodayProgress progress;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '今天已完成 ${progress.completed}/${progress.total}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Semantics(
            label: '今日任务完成进度 ${(progress.ratio * 100).round()}%',
            child: LinearProgressIndicator(
              value: progress.ratio,
              minHeight: 10,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off, size: 48),
          const SizedBox(height: 12),
          Text(
            error is ApiException
                ? (error as ApiException).message
                : '暂时无法加载今日班表',
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('重试'),
          ),
        ],
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(Icons.event_available, size: 44),
          const SizedBox(height: 8),
          const Text('今天没有任务'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.push('/plans/new'),
            icon: const Icon(Icons.add),
            label: const Text('新建任务'),
          ),
        ],
      ),
    ),
  );
}
