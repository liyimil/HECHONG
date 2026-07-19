import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fluwx/fluwx.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:uuid/uuid.dart';

import '../../../core/auth/session_store.dart';
import 'auth_repository.dart';

class ExternalAuthClient {
  ExternalAuthClient(this._repository, [Fluwx? fluwx])
    : _fluwx = fluwx ?? Fluwx();

  static const wechatAppId = String.fromEnvironment('HEPET_WECHAT_APP_ID');
  static const wechatUniversalLink = String.fromEnvironment(
    'HEPET_WECHAT_UNIVERSAL_LINK',
  );

  final AuthRepository _repository;
  final Fluwx _fluwx;

  bool get hasWechatClientConfiguration => wechatAppId.isNotEmpty;

  Future<Session> signInWithWechat() async {
    return _repository.loginWithWechat(await _authorizeWechat());
  }

  Future<void> bindWechat() async {
    await _repository.bindWechat(await _authorizeWechat());
  }

  Future<String> _authorizeWechat() async {
    if (!hasWechatClientConfiguration) {
      throw const ExternalAuthException('当前安装包未配置微信登录，请使用手机号登录');
    }
    final registered = await _fluwx.registerApi(
      appId: wechatAppId,
      universalLink: Platform.isIOS && wechatUniversalLink.isNotEmpty
          ? wechatUniversalLink
          : null,
    );
    if (!registered) throw const ExternalAuthException('微信登录初始化失败');
    if (!await _fluwx.isWeChatInstalled) {
      throw const ExternalAuthException('未检测到微信，请使用手机号登录');
    }
    final state = const Uuid().v4();
    final response = Completer<String>();
    final subscription = _fluwx.addSubscriber((event) {
      if (event is! WeChatAuthResponse ||
          event.state != state ||
          response.isCompleted) {
        return;
      }
      if (event.errCode == 0 && event.code?.isNotEmpty == true) {
        response.complete(event.code!);
      } else {
        response.completeError(const ExternalAuthException('微信授权已取消或失败'));
      }
    });
    try {
      final started = await _fluwx.authBy(
        which: NormalAuth(scope: 'snsapi_userinfo', state: state),
      );
      if (!started) throw const ExternalAuthException('无法打开微信授权');
      final code = await response.future.timeout(
        const Duration(seconds: 90),
        onTimeout: () => throw const ExternalAuthException('微信授权超时，请重试'),
      );
      return code;
    } finally {
      subscription.cancel();
    }
  }

  Future<Session> signInWithApple() async {
    final authorization = await _authorizeApple();
    return _repository.loginWithApple(
      challenge: authorization.challenge,
      identityToken: authorization.identityToken,
      authorizationCode: authorization.authorizationCode,
    );
  }

  Future<void> bindApple() async {
    final authorization = await _authorizeApple();
    await _repository.bindApple(
      challenge: authorization.challenge,
      identityToken: authorization.identityToken,
      authorizationCode: authorization.authorizationCode,
    );
  }

  Future<
    ({
      AppleNonceChallenge challenge,
      String identityToken,
      String authorizationCode,
    })
  >
  _authorizeApple() async {
    if (!Platform.isIOS) {
      throw const ExternalAuthException('当前平台不支持此 Apple 登录入口');
    }
    final challenge = await _repository.createAppleNonce();
    final hashedNonce = digestAppleNonce(challenge.nonce);
    final credential = await SignInWithApple.getAppleIDCredential(
      scopes: const [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      nonce: hashedNonce,
      state: challenge.challengeId,
    );
    if (credential.state != challenge.challengeId) {
      throw const ExternalAuthException('Apple 登录状态校验失败，请重试');
    }
    final identityToken = credential.identityToken;
    if (identityToken == null || identityToken.isEmpty) {
      throw const ExternalAuthException('Apple 未返回身份凭证，请重试');
    }
    return (
      challenge: challenge,
      identityToken: identityToken,
      authorizationCode: credential.authorizationCode,
    );
  }
}

class ExternalAuthException implements Exception {
  const ExternalAuthException(this.message);
  final String message;
}

String digestAppleNonce(String nonce) =>
    sha256.convert(utf8.encode(nonce)).toString();
