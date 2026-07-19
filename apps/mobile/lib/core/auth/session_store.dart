import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Session {
  const Session({
    required this.userId,
    required this.deviceId,
    required this.accessToken,
    required this.refreshToken,
    this.householdId,
  });

  final String userId;
  final String deviceId;
  final String accessToken;
  final String refreshToken;
  final String? householdId;

  Session copyWith({
    String? accessToken,
    String? refreshToken,
    String? householdId,
  }) => Session(
    userId: userId,
    deviceId: deviceId,
    accessToken: accessToken ?? this.accessToken,
    refreshToken: refreshToken ?? this.refreshToken,
    householdId: householdId ?? this.householdId,
  );

  Session withoutHousehold() => Session(
    userId: userId,
    deviceId: deviceId,
    accessToken: accessToken,
    refreshToken: refreshToken,
  );

  Map<String, Object?> toJson() => {
    'userId': userId,
    'deviceId': deviceId,
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'householdId': householdId,
  };

  factory Session.fromJson(Map<String, Object?> json) => Session(
    userId: json['userId']! as String,
    deviceId: json['deviceId']! as String,
    accessToken: json['accessToken']! as String,
    refreshToken: json['refreshToken']! as String,
    householdId: json['householdId'] as String?,
  );
}

class SessionStore {
  SessionStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _sessionKey = 'hepet.session.v1';
  static const _privacyConsentKey = 'hepet.privacy-consent.2026-07-18';
  static const _pushEnabledKey = 'hepet.push-enabled.v1';
  final FlutterSecureStorage _storage;

  Future<Session?> read() async {
    final value = await _storage.read(key: _sessionKey);
    if (value == null) return null;
    return Session.fromJson(jsonDecode(value) as Map<String, Object?>);
  }

  Future<void> write(Session session) =>
      _storage.write(key: _sessionKey, value: jsonEncode(session));

  Future<void> clear() => _storage.delete(key: _sessionKey);

  Future<void> acceptPrivacyPolicy() => _storage.write(
    key: _privacyConsentKey,
    value: DateTime.now().toUtc().toIso8601String(),
  );

  Future<bool> hasPrivacyConsent() async =>
      (await _storage.read(key: _privacyConsentKey)) != null;

  Future<void> withdrawPrivacyPolicy() =>
      _storage.delete(key: _privacyConsentKey);

  Future<void> setPushEnabled(bool value) =>
      _storage.write(key: _pushEnabledKey, value: '$value');

  Future<bool> isPushEnabled() async =>
      (await _storage.read(key: _pushEnabledKey)) == 'true';
}
