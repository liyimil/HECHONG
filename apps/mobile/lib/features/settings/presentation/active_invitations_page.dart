import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers.dart';
import '../../auth/auth_providers.dart';
import '../../household/data/household_repository.dart';

final activeInvitationsProvider = FutureProvider.autoDispose
    .family<List<ActiveInvitation>, String>(
      (ref, householdId) =>
          ref.watch(householdRepositoryProvider).activeInvitations(householdId),
    );

class ActiveInvitationsPage extends ConsumerStatefulWidget {
  const ActiveInvitationsPage({super.key});

  @override
  ConsumerState<ActiveInvitationsPage> createState() =>
      _ActiveInvitationsPageState();
}

class _ActiveInvitationsPageState extends ConsumerState<ActiveInvitationsPage> {
  bool busy = false;

  String timestamp(DateTime time) =>
      DateFormat('MM-dd HH:mm:ss').format(time.toLocal());

  Future<void> revoke(String householdId, ActiveInvitation invitation) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('撤销这份邀请？'),
        content: Text(
          '${invitation.creator} 于 ${timestamp(invitation.createdAt)} 创建的家庭码、链接和二维码将同时失效。已加入的成员保留原有权限。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('返回'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('确认撤销'),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        ref.read(sessionProvider).value?.householdId != householdId) {
      return;
    }
    setState(() => busy = true);
    try {
      await ref
          .read(householdRepositoryProvider)
          .revokeInvitation(householdId, invitation.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('邀请已撤销')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('请核对最新邀请列表，仍有效时可重试')));
      }
    } finally {
      if (mounted) {
        ref.invalidate(activeInvitationsProvider(householdId));
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final householdId = ref.watch(sessionProvider).value?.householdId;
    return Scaffold(
      appBar: AppBar(title: const Text('管理有效邀请')),
      body: householdId == null
          ? const Center(child: Text('请选择家庭'))
          : ref
                .watch(activeInvitationsProvider(householdId))
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Center(
                    child: OutlinedButton(
                      onPressed: () => ref.invalidate(
                        activeInvitationsProvider(householdId),
                      ),
                      child: const Text('加载失败，点击重试'),
                    ),
                  ),
                  data: (items) => RefreshIndicator(
                    onRefresh: () => ref.refresh(
                      activeInvitationsProvider(householdId).future,
                    ),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (items.isEmpty) const Center(child: Text('暂无有效邀请')),
                        for (final item in items)
                          Card(
                            child: ListTile(
                              title: Text(
                                '${item.creator} · ${switch (item.role) {
                                  'ADMIN' => '管理员',
                                  'READ_ONLY' => '只读成员',
                                  _ => '家庭成员',
                                }}',
                              ),
                              subtitle: Text(
                                '${timestamp(item.createdAt)} 创建\n${timestamp(item.expiresAt)} 到期\n剩余 ${item.remaining} 次',
                              ),
                              trailing: TextButton(
                                onPressed: busy
                                    ? null
                                    : () => revoke(householdId, item),
                                child: const Text('撤销'),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
