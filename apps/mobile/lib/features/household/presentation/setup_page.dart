import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/notifications/notification_lifecycle.dart';
import '../../auth/auth_providers.dart';

class SetupPage extends ConsumerStatefulWidget {
  const SetupPage({super.key});

  @override
  ConsumerState<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends ConsumerState<SetupPage> {
  final familyName = TextEditingController(text: '我的家庭');
  final petName = TextEditingController();
  String species = 'CAT';
  TimeOfDay time = const TimeOfDay(hour: 8, minute: 0);
  bool busy = false;

  @override
  void dispose() {
    familyName.dispose();
    petName.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (familyName.text.trim().isEmpty || petName.text.trim().isEmpty) {
      return message('请填写家庭名称和宠物名称');
    }
    setState(() => busy = true);
    try {
      final repository = ref.read(householdRepositoryProvider);
      final householdId = await repository.createHousehold(
        familyName.text.trim(),
      );
      unawaited(
        ref
            .read(analyticsProvider)
            .record('HOUSEHOLD_CREATED', householdId: householdId),
      );
      await ref.read(sessionProvider.notifier).selectHousehold(householdId);
      final petId = await repository.createPet(
        householdId,
        petName.text.trim(),
        species,
      );
      unawaited(
        ref
            .read(analyticsProvider)
            .record('PET_CREATED', householdId: householdId),
      );
      final localTime =
          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
      await repository.createBreakfastPlan(householdId, petId, localTime);
      unawaited(
        ref
            .read(analyticsProvider)
            .record('CARE_PLAN_CREATED', householdId: householdId),
      );
      await ref
          .read(notificationCoordinatorProvider)
          .enableAndRequestPermission();
      if (mounted) context.go('/today');
    } on ApiException catch (error) {
      message(error.message);
    } catch (_) {
      message('创建失败，请稍后重试');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('创建第一个班表')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('三步开始协作', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text('先添加家庭和宠物，再创建一条早餐提醒。以后都可以修改。'),
          const SizedBox(height: 24),
          TextField(
            controller: familyName,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: '家庭名称',
              prefixIcon: Icon(Icons.home_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: petName,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: '宠物名称',
              prefixIcon: Icon(Icons.pets_outlined),
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'CAT',
                icon: Icon(Icons.pets),
                label: Text('猫'),
              ),
              ButtonSegment(
                value: 'DOG',
                icon: Icon(Icons.pets),
                label: Text('狗'),
              ),
            ],
            selected: {species},
            onSelectionChanged: busy
                ? null
                : (value) => setState(() => species = value.first),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: const Icon(Icons.schedule),
            title: const Text('早餐时间'),
            subtitle: Text(time.format(context)),
            trailing: const Icon(Icons.chevron_right),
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
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: busy ? null : submit,
            icon: busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: const Text('创建并进入今日班表'),
          ),
          const SizedBox(height: 12),
          const Text(
            '此时不会申请相册、相机或通知权限；通知权限会在你主动开启提醒后再申请。',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
