import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/auth/session_store.dart';
import '../../../core/providers.dart';
import '../auth_providers.dart';
import '../data/auth_repository.dart';
import '../data/external_auth_client.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({this.inviteToken, super.key});

  final String? inviteToken;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final phone = TextEditingController();
  final code = TextEditingController();
  String? challengeId;
  bool accepted = false;
  bool busy = false;
  OAuthAvailability oauth = const OAuthAvailability(
    wechat: false,
    apple: false,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_loadOAuthAvailability());
  }

  @override
  void dispose() {
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> requestCode() async {
    if (!accepted) return _message('请先阅读并同意隐私政策');
    if (phone.text.trim().length != 11) return _message('请输入 11 位手机号');
    await _run(() async {
      await ref.read(sessionStoreProvider).acceptPrivacyPolicy();
      challengeId = await ref
          .read(authRepositoryProvider)
          .requestCode(phone.text.trim());
      if (mounted) {
        setState(() {});
        _message('验证码已发送');
      }
    });
  }

  Future<void> login() async {
    if (challengeId == null) return _message('请先获取验证码');
    if (code.text.trim().length != 6) return _message('请输入 6 位验证码');
    await _run(() async {
      final repository = ref.read(authRepositoryProvider);
      final session = await repository.verifyCode(
        challengeId: challengeId!,
        phone: phone.text.trim(),
        code: code.text.trim(),
      );
      await _finishLogin(session);
    });
  }

  Future<void> _loadOAuthAvailability() async {
    final value = await ref.read(authRepositoryProvider).oauthAvailability();
    if (mounted) setState(() => oauth = value);
  }

  Future<void> _loginWithWechat() => _externalLogin(
    () => ref.read(externalAuthClientProvider).signInWithWechat(),
  );

  Future<void> _loginWithApple() => _externalLogin(
    () => ref.read(externalAuthClientProvider).signInWithApple(),
  );

  Future<void> _externalLogin(Future<Session> Function() authenticate) async {
    if (!accepted) return _message('请先阅读并同意隐私政策');
    await _run(() async {
      await ref.read(sessionStoreProvider).acceptPrivacyPolicy();
      await _finishLogin(await authenticate());
    });
  }

  Future<void> _finishLogin(Session session) async {
    await ref.read(sessionProvider.notifier).save(session);
    unawaited(ref.read(analyticsProvider).record('REGISTRATION_COMPLETED'));
    if (widget.inviteToken != null) {
      if (mounted) {
        context.go(
          '/join?token=${Uri.encodeQueryComponent(widget.inviteToken!)}',
        );
      }
      return;
    }
    final households = await ref.read(householdRepositoryProvider).list();
    if (!mounted) return;
    if (households.isEmpty) {
      context.go('/setup');
    } else {
      await ref
          .read(sessionProvider.notifier)
          .selectHousehold(households.first.id);
      if (mounted) context.go('/today');
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
    } on ApiException catch (error) {
      _message(error.message);
    } on ExternalAuthException catch (error) {
      _message(error.message);
    } catch (_) {
      _message('操作失败，请稍后重试');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _message(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.pets,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  '和宠',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  '家里谁喂过、遛过、喂过药，一眼就知道',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 32),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: const InputDecoration(
                    labelText: '手机号',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                if (challengeId != null)
                  TextField(
                    controller: code,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    decoration: const InputDecoration(
                      labelText: '验证码',
                      prefixIcon: Icon(Icons.password),
                    ),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: accepted,
                  onChanged: busy
                      ? null
                      : (value) => setState(() => accepted = value ?? false),
                  title: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('我已阅读并同意'),
                      TextButton(
                        onPressed: () => context.push('/privacy'),
                        child: const Text('隐私政策'),
                      ),
                      const Text('与'),
                      TextButton(
                        onPressed: () => context.push('/terms'),
                        child: const Text('用户协议'),
                      ),
                    ],
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : challengeId == null
                      ? requestCode
                      : login,
                  icon: busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          challengeId == null
                              ? Icons.sms_outlined
                              : Icons.login,
                        ),
                  label: Text(challengeId == null ? '获取验证码' : '登录'),
                ),
                if ((oauth.wechat &&
                        ref
                            .read(externalAuthClientProvider)
                            .hasWechatClientConfiguration) ||
                    (oauth.apple && Platform.isIOS)) ...[
                  const SizedBox(height: 18),
                  const Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text('其他登录方式'),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (oauth.wechat &&
                    ref
                        .read(externalAuthClientProvider)
                        .hasWechatClientConfiguration)
                  OutlinedButton.icon(
                    onPressed: busy ? null : _loginWithWechat,
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: const Text('微信登录'),
                  ),
                if (oauth.apple && Platform.isIOS) ...[
                  const SizedBox(height: 10),
                  IgnorePointer(
                    ignoring: busy,
                    child: Opacity(
                      opacity: busy ? 0.55 : 1,
                      child: SignInWithAppleButton(
                        onPressed: _loginWithApple,
                        height: 48,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  '当前平台：${Platform.isIOS ? 'iOS' : 'Android'}。通知权限会在创建提醒后再申请。',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
