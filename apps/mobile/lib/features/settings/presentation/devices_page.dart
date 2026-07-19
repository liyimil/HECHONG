import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_exception.dart';
import '../../auth/auth_providers.dart';
import '../../household/data/household_repository.dart';

final devicesProvider = FutureProvider<List<LoginDevice>>(
  (ref) => ref.watch(householdRepositoryProvider).listDevices(),
);

class DevicesPage extends ConsumerWidget {
  const DevicesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devices = ref.watch(devicesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('登录设备')),
      body: devices.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: FilledButton.icon(
            onPressed: () => ref.invalidate(devicesProvider),
            icon: const Icon(Icons.refresh),
            label: Text(error is ApiException ? error.message : '重新加载'),
          ),
        ),
        data: (items) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('撤销后，该设备的刷新令牌和推送标识立即失效。'),
            const SizedBox(height: 12),
            for (final device in items)
              Card(
                child: ListTile(
                  leading: Icon(
                    device.platform == 'IOS'
                        ? Icons.phone_iphone
                        : Icons.phone_android,
                  ),
                  title: Text(
                    device.current
                        ? '${device.platform}（当前设备）'
                        : device.platform,
                  ),
                  subtitle: Text(
                    device.revoked
                        ? '已撤销'
                        : '最近活跃 ${DateFormat('yyyy-MM-dd HH:mm').format(device.lastSeenAt.toLocal())}',
                  ),
                  trailing: device.current || device.revoked
                      ? null
                      : TextButton(
                          onPressed: () => _revoke(context, ref, device),
                          child: const Text('撤销'),
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _revoke(
    BuildContext context,
    WidgetRef ref,
    LoginDevice device,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('撤销这台设备？'),
        content: const Text('该设备需要重新登录，且不再接收家庭提醒。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认撤销'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(householdRepositoryProvider).revokeDevice(device.id);
      ref.invalidate(devicesProvider);
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }
}
