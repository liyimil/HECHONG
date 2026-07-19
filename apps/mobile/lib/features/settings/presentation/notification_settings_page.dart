import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../auth/auth_providers.dart';
import '../../household/data/household_repository.dart';

class NotificationSettingsPage extends ConsumerStatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  ConsumerState<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState
    extends ConsumerState<NotificationSettingsPage> {
  late Future<_NotificationSettingsData> data;
  final Set<String> busyScopes = {};

  static const taskTypes = <String, String>{
    'FEEDING': '喂食',
    'WATER': '换水',
    'WALK': '遛狗',
    'MEDICATION': '用药',
    'LITTER': '清理猫砂',
    'BATH': '洗澡',
    'DEWORMING': '驱虫',
    'VACCINATION': '疫苗',
    'CUSTOM': '自定义任务',
  };

  @override
  void initState() {
    super.initState();
    data = load();
  }

  Future<_NotificationSettingsData> load() async {
    final session = await ref.read(sessionProvider.future);
    final householdId = session!.householdId!;
    final repository = ref.read(householdRepositoryProvider);
    final values = await Future.wait([
      repository.listPets(householdId),
      repository.listNotificationPreferences(householdId),
    ]);
    return _NotificationSettingsData(
      householdId: householdId,
      pets: values[0] as List<PetDetail>,
      preferences: values[1] as List<NotificationPreference>,
    );
  }

  Future<void> setPreference(
    _NotificationSettingsData current, {
    String? petId,
    String? taskType,
    required bool enabled,
  }) async {
    final scope = '${petId ?? '*'}:${taskType ?? '*'}';
    setState(() => busyScopes.add(scope));
    try {
      await ref
          .read(householdRepositoryProvider)
          .setNotificationPreference(
            current.householdId,
            petId: petId,
            taskType: taskType,
            enabled: enabled,
          );
      if (mounted) setState(() => data = load());
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => busyScopes.remove(scope));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('任务提醒设置')),
    body: FutureBuilder<_NotificationSettingsData>(
      future: data,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: FilledButton.icon(
              onPressed: () => setState(() => data = load()),
              icon: const Icon(Icons.refresh),
              label: const Text('重新加载'),
            ),
          );
        }
        final current = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('未单独设置时会继承家庭提醒开关。拒绝系统通知权限不影响应用内任务。'),
            const SizedBox(height: 12),
            _PreferenceSwitch(
              icon: Icons.home_outlined,
              title: '本家庭全部提醒',
              subtitle: '家庭级总开关',
              value: current.enabled(),
              busy: busyScopes.contains('*:*'),
              onChanged: (value) => setPreference(current, enabled: value),
            ),
            const SizedBox(height: 16),
            Text('按宠物', style: Theme.of(context).textTheme.titleMedium),
            for (final pet in current.pets)
              _PreferenceSwitch(
                icon: Icons.pets,
                title: pet.name,
                subtitle: '覆盖该宠物的全部任务提醒',
                value: current.enabled(petId: pet.id),
                busy: busyScopes.contains('${pet.id}:*'),
                onChanged: (value) =>
                    setPreference(current, petId: pet.id, enabled: value),
              ),
            const SizedBox(height: 16),
            Text('按任务类型', style: Theme.of(context).textTheme.titleMedium),
            for (final entry in taskTypes.entries)
              _PreferenceSwitch(
                icon: entry.key == 'MEDICATION'
                    ? Icons.medication_outlined
                    : Icons.task_alt,
                title: entry.value,
                subtitle: entry.key == 'MEDICATION'
                    ? '用药提醒不会与普通任务合并'
                    : '覆盖所有宠物的此类任务',
                value: current.enabled(taskType: entry.key),
                busy: busyScopes.contains('*:${entry.key}'),
                onChanged: (value) =>
                    setPreference(current, taskType: entry.key, enabled: value),
              ),
          ],
        );
      },
    ),
  );
}

class _PreferenceSwitch extends StatelessWidget {
  const _PreferenceSwitch({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.busy,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    secondary: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle),
    value: value,
    onChanged: busy ? null : onChanged,
  );
}

class _NotificationSettingsData {
  const _NotificationSettingsData({
    required this.householdId,
    required this.pets,
    required this.preferences,
  });

  final String householdId;
  final List<PetDetail> pets;
  final List<NotificationPreference> preferences;

  bool enabled({String? petId, String? taskType}) {
    final exact = preferences
        .where((item) => item.petId == petId && item.taskType == taskType)
        .firstOrNull;
    if (exact != null) return exact.enabled;
    return preferences
            .where((item) => item.petId == null && item.taskType == null)
            .firstOrNull
            ?.enabled ??
        true;
  }
}
