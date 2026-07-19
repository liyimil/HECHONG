import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session_store.dart';

class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  Future<String> requestCode(String phone) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/auth/sms/request',
        data: {'phone': phone, 'consentVersion': '2026-07-18-v1'},
        options: Options(extra: {'public': true}),
      );
      return response.data!['challengeId'] as String;
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<Session> verifyCode({
    required String challengeId,
    required String phone,
    required String code,
  }) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/auth/sms/verify',
        data: {
          'challengeId': challengeId,
          'phone': phone,
          'code': code,
          'platform': Platform.isIOS ? 'IOS' : 'ANDROID',
        },
        options: Options(extra: {'public': true}),
      );
      return _session(response.data!);
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<OAuthAvailability> oauthAvailability() async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>(
        '/auth/oauth/config',
        options: Options(extra: {'public': true}),
      );
      return OAuthAvailability(
        wechat: response.data?['wechat'] == true,
        apple: response.data?['apple'] == true,
      );
    } catch (_) {
      return const OAuthAvailability(wechat: false, apple: false);
    }
  }

  Future<AppleNonceChallenge> createAppleNonce() async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/auth/oauth/apple/nonce',
        options: Options(extra: {'public': true}),
      );
      final data = response.data!;
      return AppleNonceChallenge(
        challengeId: data['challengeId'] as String,
        nonce: data['nonce'] as String,
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<Session> loginWithWechat(String code) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/auth/oauth/wechat',
        data: {
          'code': code,
          'consentVersion': '2026-07-18-v1',
          'platform': Platform.isIOS ? 'IOS' : 'ANDROID',
        },
        options: Options(extra: {'public': true}),
      );
      return _session(response.data!);
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<Session> loginWithApple({
    required AppleNonceChallenge challenge,
    required String identityToken,
    required String authorizationCode,
  }) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/auth/oauth/apple',
        data: {
          'identityToken': identityToken,
          'authorizationCode': authorizationCode,
          'challengeId': challenge.challengeId,
          'nonce': challenge.nonce,
          'consentVersion': '2026-07-18-v1',
          'platform': Platform.isIOS ? 'IOS' : 'ANDROID',
        },
        options: Options(extra: {'public': true}),
      );
      return _session(response.data!);
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<LoginMethods> loginMethods() async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>(
        '/auth/identities',
      );
      return LoginMethods(
        phone: response.data?['phone'] == true,
        providers: ((response.data?['providers'] as List<dynamic>?) ?? const [])
            .cast<String>()
            .toSet(),
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<void> bindWechat(String code) async {
    try {
      await _api.dio.post<void>(
        '/auth/identities/wechat',
        data: {'code': code},
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<void> bindApple({
    required AppleNonceChallenge challenge,
    required String identityToken,
    required String authorizationCode,
  }) async {
    try {
      await _api.dio.post<void>(
        '/auth/identities/apple',
        data: {
          'identityToken': identityToken,
          'authorizationCode': authorizationCode,
          'challengeId': challenge.challengeId,
          'nonce': challenge.nonce,
        },
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<void> unlinkIdentity(String provider) async {
    try {
      await _api.dio.delete<void>('/auth/identities/$provider');
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Session _session(Map<String, dynamic> data) => Session(
    userId: data['userId'] as String,
    deviceId: data['deviceId'] as String,
    accessToken: data['accessToken'] as String,
    refreshToken: data['refreshToken'] as String,
  );
}

class OAuthAvailability {
  const OAuthAvailability({required this.wechat, required this.apple});

  final bool wechat;
  final bool apple;
}

class AppleNonceChallenge {
  const AppleNonceChallenge({required this.challengeId, required this.nonce});

  final String challengeId;
  final String nonce;
}

class LoginMethods {
  const LoginMethods({required this.phone, required this.providers});

  final bool phone;
  final Set<String> providers;
}
