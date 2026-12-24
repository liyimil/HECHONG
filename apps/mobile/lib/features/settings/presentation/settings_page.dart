import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as paths;
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/notifications/notification_lifecycle.dart';
import '../../auth/auth_providers.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/data/external_auth_client.dart';
import '../../household/data/household_repository.dart';
import 'active_invitations_page.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool notifications = true;
  bool busy = false;
  late Future<List<HouseholdMember>> members;
  late Future<LoginMethods> loginMethods;
  OAuthAvailability oauth = const OAuthAvailability(
    wechat: false,
    apple: false,
  );

  @override
  void initState() {
    super.initState();
    members = loadMembers();
    loginMethods = ref.read(authRepositoryProvider).loginMethods();
    unawaited(loadNotificationState());
    unawaited(loadOAuthAvailability());
  }

  Future<String> householdId() async =>
      (await ref.read(sessionProvider.future))!.householdId!;

  Future<List<HouseholdMember>> loadMembers() async =>
      ref.read(householdRepositoryProvider).listMembers(await householdId());

  Future<void> loadNotificationState() async {
    try {
      final preferences = await ref
          .read(householdRepositoryProvider)
          .listNotificationPreferences(await householdId());
      final household = preferences
          .where((item) => item.petId == null && item.taskType == null)
          .firstOrNull;
      if (mounted) setState(() => notifications = household?.enabled ?? true);
    } catch (_) {
      // The visible switch keeps its safe default until the user retries an action.
    }
  }

  Future<void> loadOAuthAvailability() async {
    final value = await ref.read(authRepositoryProvider).oauthAvailability();
    if (mounted) setState(() => oauth = value);
  }

  Future<void> bindLoginIdentity(String provider) async {
    await run(() async {
      final client = ref.read(externalAuthClientProvider);
      if (provider == 'WECHAT') {
        await client.bindWechat();
      } else {
        await client.bindApple();
      }
      if (mounted) {
        setState(
          () => loginMethods = ref.read(authRepositoryProvider).loginMethods(),
        );
      }
      message(provider == 'WECHAT' ? '微信已绑定' : 'Apple 登录已绑定');
    });
  }

  Future<void> unlinkLoginIdentity(String provider) async {
    final label = provider == 'WECHAT' ? '微信' : 'Apple 登录';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('解绑$label？'),
        content: const Text('解绑后不能再用此方式登录。系统不会允许解绑账号的最后一种登录方式。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认解绑'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await run(() async {
      await ref.read(authRepositoryProvider).unlinkIdentity(provider);
      if (mounted) {
        setState(
          () => loginMethods = ref.read(authRepositoryProvider).loginMethods(),
        );
      }
      message('$label已解绑');
    });
  }

  Future<void> invite() async {
    await run(() async {
      final data = await ref
          .read(householdRepositoryProvider)
          .createInvitation(await householdId());
      unawaited(
        ref
            .read(analyticsProvider)
            .record('INVITATION_STARTED', householdId: await householdId()),
      );
      if (!mounted) return;
      final token = data['token'] as String?;
      final code = data['code'] as String?;
      final link = token == null
          ? null
          : 'hepet://join?token=${Uri.encodeQueryComponent(token)}';
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('邀请家庭成员'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (link != null)
                  SizedBox.square(
                    dimension: 180,
                    child: QrImageView(
                      data: link,
                      size: 180,
                      semanticsLabel: '家庭邀请二维码',
                    ),
                  ),
                const SizedBox(height: 12),
                SelectableText('家庭码：${code ?? '—'}\n\n有效期 24 小时，请只发送给信任的人。'),
              ],
            ),
          ),
          actions: [
            if (link != null)
              TextButton.icon(
                onPressed: () => SharePlus.instance.share(
                  ShareParams(text: '邀请你加入和宠家庭：$link\n家庭码：$code'),
                ),
                icon: const Icon(Icons.share_outlined),
                label: const Text('微信/系统分享'),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('完成'),
            ),
          ],
        ),
      );
    });
  }

  Future<void> manageMember(HouseholdMember member, String action) async {
    await run(() async {
      final repository = ref.read(householdRepositoryProvider);
      final familyId = await householdId();
      if (action == 'REVOKE') {
        await repository.revokeMember(familyId, member);
      } else {
        await repository.updateMemberRole(familyId, member, action);
      }
      setState(() => members = loadMembers());
    });
  }

  Future<void> exportData() async {
    await run(() async {
      final csv = await ref
          .read(householdRepositoryProvider)
          .exportCsv(await householdId());
      final directory = await getApplicationDocumentsDirectory();
      final file = File(paths.join(directory.path, 'hepet-care-data.csv'));
      await file.writeAsString(csv, flush: true);
      message('数据已导出到 ${file.path}');
    });
  }

  Future<void> deleteAccount() async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('申请注销账号'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('账号将在 7 天冷静期后删除。请输入“注销账号”确认。'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(labelText: '确认文字'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, controller.text.trim() == '注销账号'),
            child: const Text('提交申请'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (confirmed != true) return;
    await run(() async {
      await ref.read(householdRepositoryProvider).requestAccountDeletion();
      unawaited(
        ref
            .read(analyticsProvider)
            .record(
              'ACCOUNT_DELETION_REQUESTED',
              householdId: await householdId(),
            ),
      );
      await ref.read(sessionProvider.notifier).clear();
      if (mounted) context.go('/login');
    });
  }

  Future<void> deleteHousehold() async {
    final repository = ref.read(householdRepositoryProvider);
    final household = await repository.getHousehold(await householdId());
    if (!mounted) return;
    if (household.role != 'CREATOR') {
      return message('只有家庭创建者可以删除家庭');
    }
    final controller = TextEditingController();
    var exportAcknowledged = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('申请删除家庭'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('家庭权限会立即收回，数据将在 7 天冷静期后清理。历史审计按合规规则保留。'),
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: exportAcknowledged,
                  onChanged: (value) =>
                      setDialogState(() => exportAcknowledged = value ?? false),
                  title: const Text('我已按需导出家庭数据'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: InputDecoration(
                    labelText: '输入家庭名“${household.name}”确认',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed:
                  exportAcknowledged && controller.text.trim() == household.name
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              child: const Text('申请删除'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (confirmed != true) return;
    await repository.requestHouseholdDeletion(household);
    await ref.read(sessionProvider.notifier).clearHouseholdSelection();
    if (mounted) context.go('/setup');
  }

  Future<void> withdrawPrivacyConsent() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('撤回隐私同意？'),
        content: const Text(
          '撤回后将停止极光推送等第三方 SDK、清除本机登录状态并返回登录页。核心数据不会因此删除；你可以之后重新阅读政策并登录。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认撤回'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(householdRepositoryProvider).withdrawPrivacyConsent();
    await ref.read(notificationCoordinatorProvider).disable();
    await ref.read(sessionStoreProvider).withdrawPrivacyPolicy();
    await ref.read(sessionProvider.notifier).clear();
    if (mounted) context.go('/login');
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
    } on ApiException catch (error) {
      message(error.message);
    } on ExternalAuthException catch (error) {
      message(error.message);
    } catch (_) {
      message('操作失败，请稍后重试');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(value)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('我的')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('登录与安全', style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: Column(
            children: [
              FutureBuilder<LoginMethods>(
                future: loginMethods,
                builder: (context, snapshot) {
                  final methods = snapshot.data;
                  final providers = methods?.providers ?? const <String>{};
                  final wechatAvailable =
                      oauth.wechat &&
                      ref
                          .read(externalAuthClientProvider)
                          .hasWechatClientConfiguration;
                  return Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.phone_outlined),
                        title: const Text('手机号'),
                        subtitle: Text(
                          methods == null
                              ? '正在读取登录方式'
                              : methods.phone
                              ? '已绑定，可用于短信登录'
                              : '未绑定；仍可绑定其他已验证方式',
                        ),
                        trailing: methods?.phone == true
                            ? const Icon(Icons.check_circle_outline)
                            : null,
                      ),
                      if (wechatAvailable)
                        _identityTile(
                          provider: 'WECHAT',
                          label: '微信',
                          icon: Icons.chat_bubble_outline,
                          bound: providers.contains('WECHAT'),
                        ),
                      if (oauth.apple && Platform.isIOS)
                        _identityTile(
                          provider: 'APPLE',
                          label: 'Apple 登录',
                          icon: Icons.apple,
                          bound: providers.contains('APPLE'),
                        ),
                      ListTile(
                        leading: const Icon(Icons.devices_outlined),
                        title: const Text('登录设备'),
                        subtitle: const Text('查看并撤销其他设备'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/devices'),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('家庭协作', style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: Column(
            children: [
              FutureBuilder<List<HouseholdMember>>(
                future: members,
                builder: (context, snapshot) {
                  final userId = ref.watch(sessionProvider).value?.userId;
                  final manager = snapshot.data?.any(
                    (member) =>
                        member.userId == userId &&
                        const ['CREATOR', 'ADMIN'].contains(member.role),
                  );
                  if (manager != true) return const SizedBox.shrink();
                  return Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_add_alt_1),
                        title: const Text('邀请家庭成员'),
                        subtitle: const Text('生成 24 小时有效的家庭码'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: busy ? null : invite,
                      ),
                      ListTile(
                        leading: const Icon(Icons.link_outlined),
                        title: const Text('管理有效邀请'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: busy
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const ActiveInvitationsPage(),
                                ),
                              ),
                      ),
                    ],
                  );
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.notifications_outlined),
                title: const Text('接收本家庭任务提醒'),
                subtitle: const Text('系统通知权限仅在你主动开启提醒后申请'),
                value: notifications,
                onChanged: busy
                    ? null
                    : (value) async {
                        final previous = notifications;
                        setState(() => notifications = value);
                        await run(() async {
                          try {
                            if (value) {
                              await ref
                                  .read(notificationCoordinatorProvider)
                                  .enableAndRequestPermission();
                            }
                            await ref
                                .read(householdRepositoryProvider)
                                .setHouseholdNotifications(
                                  await householdId(),
                                  value,
                                );
                          } catch (_) {
                            if (mounted) {
                              setState(() => notifications = previous);
                            }
                            rethrow;
                          }
                        });
                      },
              ),
              ListTile(
                leading: const Icon(Icons.tune),
                title: const Text('按宠物和任务类型设置'),
                subtitle: const Text('单独关闭某只宠物或某类任务的提醒'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/notification-settings'),
              ),
              const Divider(height: 1),
              FutureBuilder<List<HouseholdMember>>(
                future: members,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: LinearProgressIndicator(),
                    );
                  }
                  final currentUserId = ref
                      .watch(sessionProvider)
                      .value
                      ?.userId;
                  return Column(
                    children: [
                      for (final member in snapshot.data!)
                        ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: Text(member.nickname),
                          subtitle: Text(_roleName(member.role)),
                          trailing:
                              member.userId == currentUserId ||
                                  member.role == 'CREATOR'
                              ? null
                              : PopupMenuButton<String>(
                                  tooltip: '管理成员',
                                  onSelected: (action) =>
                                      manageMember(member, action),
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'ADMIN',
                                      child: Text('设为管理员'),
                                    ),
                                    PopupMenuItem(
                                      value: 'MEMBER',
                                      child: Text('设为家庭成员'),
                                    ),
                                    PopupMenuItem(
                                      value: 'READ_ONLY',
                                      child: Text('设为只读成员'),
                                    ),
                                    PopupMenuDivider(),
                                    PopupMenuItem(
                                      value: 'REVOKE',
                                      child: Text('移出家庭'),
                                    ),
                                  ],
                                ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const Icon(Icons.workspace_premium_outlined),
            title: const Text('和宠家庭版'),
            subtitle: const Text('家庭付费，成员免费加入；历史记录不会被锁定'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/premium'),
          ),
        ),
        const SizedBox(height: 16),
        Text('数据与隐私', style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('隐私政策与用户协议'),
                subtitle: const Text('查看当前版本、处理目的和数据权利'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/privacy'),
              ),
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: const Text('导出照护数据'),
                subtitle: const Text('导出完整 CSV，会员到期后仍可访问历史'),
                onTap: busy ? null : exportData,
              ),
              ListTile(
                leading: const Icon(Icons.house_outlined),
                title: const Text('删除当前家庭'),
                subtitle: const Text('仅创建者；需确认已导出，7 天冷静期'),
                onTap: busy ? null : () => run(() async => deleteHousehold()),
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('撤回隐私同意'),
                subtitle: const Text('停止第三方 SDK 并清除本机登录状态'),
                onTap: busy
                    ? null
                    : () => run(() async => withdrawPrivacyConsent()),
              ),
              ListTile(
                leading: const Icon(Icons.delete_forever_outlined),
                title: const Text('注销账号'),
                subtitle: const Text('7 天冷静期，不会删除其他家庭成员账号'),
                onTap: busy ? null : deleteAccount,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: busy
              ? null
              : () => run(() async {
                  await ref.read(notificationCoordinatorProvider).disable();
                  await ref.read(householdRepositoryProvider).logout();
                  await ref.read(sessionProvider.notifier).clear();
                  if (mounted) this.context.go('/login');
                }),
          icon: const Icon(Icons.logout),
          label: const Text('退出登录'),
        ),
        const SizedBox(height: 16),
        const Text(
          '和宠 1.0.0 · 用户记录仅用于照护协作，不构成诊断或兽医建议。',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );

  String _roleName(String role) => switch (role) {
    'CREATOR' => '家庭创建者',
    'ADMIN' => '管理员',
    'READ_ONLY' => '只读成员',
    _ => '家庭成员',
  };

  Widget _identityTile({
    required String provider,
    required String label,
    required IconData icon,
    required bool bound,
  }) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    subtitle: Text(bound ? '已绑定' : '未绑定；绑定前需重新授权'),
    trailing: TextButton(
      onPressed: busy
          ? null
          : () => bound
                ? unlinkLoginIdentity(provider)
                : bindLoginIdentity(provider),
      child: Text(bound ? '解绑' : '绑定'),
    ),
  );
}
