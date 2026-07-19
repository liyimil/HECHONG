import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../auth/auth_providers.dart';

class JoinPage extends ConsumerStatefulWidget {
  const JoinPage({this.token, this.initialCode, super.key});

  final String? token;
  final String? initialCode;

  @override
  ConsumerState<JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends ConsumerState<JoinPage> {
  late final TextEditingController code = TextEditingController(
    text: widget.initialCode,
  );
  Map<String, dynamic>? preview;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    if (widget.token != null || code.text.length == 6) {
      WidgetsBinding.instance.addPostFrameCallback((_) => loadPreview());
    }
  }

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> loadPreview() async {
    if (widget.token == null && code.text.trim().length != 6) {
      setState(() => error = '请输入 6 位家庭码');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      preview = await ref
          .read(householdRepositoryProvider)
          .previewInvitation(
            token: widget.token,
            code: widget.token == null ? code.text.trim() : null,
          );
    } on ApiException catch (exception) {
      error = exception.message;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> accept() async {
    final session = await ref.read(sessionProvider.future);
    if (!mounted) return;
    if (session == null) {
      final query = widget.token == null
          ? ''
          : '?inviteToken=${Uri.encodeQueryComponent(widget.token!)}';
      context.go('/login$query');
      return;
    }
    setState(() => busy = true);
    try {
      final householdId = await ref
          .read(householdRepositoryProvider)
          .acceptInvitation(
            token: widget.token,
            code: widget.token == null ? code.text.trim() : null,
          );
      await ref.read(sessionProvider.notifier).selectHousehold(householdId);
      unawaited(
        ref
            .read(analyticsProvider)
            .record('INVITATION_ACCEPTED', householdId: householdId),
      );
      if (mounted) context.go('/today');
    } on ApiException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final household = preview?['household'] as Map<String, dynamic>?;
    final pets =
        (preview?['pets'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
        const [];
    return Scaffold(
      appBar: AppBar(title: const Text('加入家庭')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (widget.token == null) ...[
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: '六位家庭码',
                prefixIcon: Icon(Icons.pin_outlined),
              ),
              onSubmitted: (_) => loadPreview(),
            ),
            FilledButton(
              onPressed: busy ? null : loadPreview,
              child: const Text('查看家庭'),
            ),
          ],
          if (busy)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (error != null) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.error_outline),
                title: Text(error!),
                subtitle: const Text('请检查邀请码是否正确且未过期'),
              ),
            ),
          ],
          if (household != null) ...[
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      household['name'] as String,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text('将以${_role(preview!['role'] as String)}身份加入'),
                    const Divider(height: 28),
                    for (final pet in pets)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(child: Icon(Icons.pets)),
                        title: Text(pet['name'] as String),
                        subtitle: Text(pet['species'] == 'DOG' ? '狗' : '猫'),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: busy ? null : accept,
              icon: const Icon(Icons.group_add),
              label: Text(
                ref.watch(sessionProvider).value == null ? '登录并加入' : '确认加入',
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _role(String value) => switch (value) {
    'ADMIN' => '管理员',
    'READ_ONLY' => '只读成员',
    _ => '家庭成员',
  };
}
