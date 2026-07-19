// Public named arguments are intentionally mapped to private dependencies.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:jpush_flutter/jpush_flutter.dart';
import 'package:jpush_flutter/jpush_interface.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../auth/session_store.dart';

enum NotificationActionOutcome {
  completed,
  snoozed,
  confirmationRequired,
  failed,
}

class NotificationActionResult {
  const NotificationActionResult(this.outcome, this.message);
  final NotificationActionOutcome outcome;
  final String message;
}

class NotificationCoordinator {
  NotificationCoordinator({
    required ApiClient api,
    required SessionStore sessions,
    required void Function(String? taskId) onOpenTask,
    required void Function(bool granted) onPermissionResult,
    required void Function(String outcome) onActionCompleted,
    JPushFlutterInterface? jpush,
  }) : _api = api,
       _sessions = sessions,
       _onOpenTask = onOpenTask,
       _onPermissionResult = onPermissionResult,
       _onActionCompleted = onActionCompleted,
       _jpush = jpush ?? JPush.newJPush();

  static const _appKey = String.fromEnvironment('HEPET_JPUSH_APP_KEY');
  static const _production = bool.fromEnvironment('HEPET_PRODUCTION');
  final ApiClient _api;
  final SessionStore _sessions;
  final void Function(String? taskId) _onOpenTask;
  final void Function(bool granted) _onPermissionResult;
  final void Function(String outcome) _onActionCompleted;
  final JPushFlutterInterface _jpush;
  bool _initialized = false;

  Future<void> initializeIfEnabled() async {
    if (!await _sessions.isPushEnabled()) return;
    await _initialize(requestPermission: false);
  }

  Future<void> enableAndRequestPermission() async {
    await _sessions.setPushEnabled(true);
    await _initialize(requestPermission: true);
  }

  Future<void> _initialize({required bool requestPermission}) async {
    if (!await _sessions.hasPrivacyConsent() || _appKey.isEmpty) return;
    if (!_initialized) {
      _initialized = true;
      _jpush.addEventHandler(
        onOpenNotification: _handleOpenedNotification,
        onReceiveNotificationAuthorization: (event) async {
          _onPermissionResult(
            event['isEnabled'] == true || event['authorizationStatus'] == 2,
          );
        },
        onConnected: (_) async => _registerCurrentDevice(),
      );
      _jpush.setup(
        appKey: _appKey,
        production: _production,
        channel: 'official',
        debug: !_production,
      );
      _jpush.setCollectControl(
        imsi: false,
        mac: false,
        wifi: false,
        bssid: false,
        ssid: false,
        imei: false,
        cell: false,
        gps: false,
      );
      unawaited(_registerCurrentDevice());
    }
    if (requestPermission) {
      if (Platform.isIOS) {
        _jpush.applyPushAuthority();
      } else {
        _jpush.requestRequiredPermission();
      }
    }
  }

  Future<void> _registerCurrentDevice() async {
    try {
      final registrationId = await _jpush.getRegistrationID();
      if (registrationId.length < 10) return;
      await _api.dio.post<Map<String, dynamic>>(
        '/devices/current/push/register',
        data: {
          'requestId': const Uuid().v4(),
          'platform': Platform.isIOS ? 'IOS' : 'ANDROID',
          'provider': 'JPUSH',
          'registrationId': registrationId,
        },
      );
    } catch (_) {
      // The next JPush connection or app resume will retry registration.
    }
  }

  Future<void> disable() async {
    await _sessions.setPushEnabled(false);
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/devices/current/push/unregister',
        data: {'requestId': const Uuid().v4()},
      );
    } catch (_) {
      // Session revocation also makes the server-side device ineligible.
    }
    if (_initialized) await _jpush.stopPush();
  }

  Future<NotificationActionResult> performAction({
    required String action,
    required String? householdId,
    required String? notificationId,
    required String? taskId,
    required int? taskVersion,
    required bool requiresConfirmation,
    bool navigate = true,
  }) async {
    if (taskId == null || householdId == null) {
      return const NotificationActionResult(
        NotificationActionOutcome.failed,
        '通知信息不完整，请进入今日班表查看最新状态。',
      );
    }
    if (action == 'complete' && requiresConfirmation) {
      if (navigate) _onOpenTask(taskId);
      return const NotificationActionResult(
        NotificationActionOutcome.confirmationRequired,
        '高风险任务必须进入应用核对宠物、药物和剂量后完成。',
      );
    }
    try {
      if (action == 'complete') {
        if (taskVersion == null) {
          throw const ApiException('TASK_VERSION_REQUIRED', '任务版本缺失，请刷新后重试。');
        }
        await _api.dio.post<Map<String, dynamic>>(
          '/households/$householdId/care-tasks/$taskId/complete',
          data: {
            'requestId': const Uuid().v4(),
            'expectedVersion': taskVersion,
            'performedAt': DateTime.now().toUtc().toIso8601String(),
            'source': 'NOTIFICATION',
          },
        );
        _onActionCompleted('SUCCESS');
        if (navigate) _onOpenTask(taskId);
        return const NotificationActionResult(
          NotificationActionOutcome.completed,
          '任务已完成，其他家庭成员会看到最新状态。',
        );
      }
      if (action == 'snooze' && notificationId != null) {
        await _api.dio.post<Map<String, dynamic>>(
          '/notifications/$notificationId/snooze',
          data: {'requestId': const Uuid().v4(), 'minutes': 10},
        );
        if (navigate) _onOpenTask(taskId);
        return const NotificationActionResult(
          NotificationActionOutcome.snoozed,
          '已在 10 分钟后再次提醒。',
        );
      }
      return const NotificationActionResult(
        NotificationActionOutcome.failed,
        '无法识别通知操作，请进入今日班表处理。',
      );
    } catch (error) {
      if (action == 'complete') _onActionCompleted('FAILED');
      if (navigate) _onOpenTask(taskId);
      return NotificationActionResult(
        NotificationActionOutcome.failed,
        _api.mapError(error).message,
      );
    }
  }

  Future<void> _handleOpenedNotification(Map<String, dynamic> event) async {
    final actionIdentifier = event['actionIdentifier'] as String?;
    final extras = _extras(event);
    final action = switch (actionIdentifier) {
      'HEPET_COMPLETE' => 'complete',
      'HEPET_SNOOZE' => 'snooze',
      _ => null,
    };
    if (action == null) {
      _onOpenTask(_string(extras, 'taskId') ?? _taskId(event));
      return;
    }
    await performAction(
      action: action,
      householdId: _string(extras, 'householdId'),
      notificationId: _string(extras, 'notificationId'),
      taskId: _string(extras, 'taskId'),
      taskVersion: int.tryParse(_string(extras, 'taskVersion') ?? ''),
      requiresConfirmation: _boolean(extras, 'requiresConfirmation'),
    );
  }

  Map<String, dynamic> _extras(Map<String, dynamic> event) {
    final raw = event['extras'];
    if (raw is Map) return raw.cast<String, dynamic>();
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return decoded.cast<String, dynamic>();
      } catch (_) {
        return event;
      }
    }
    return event;
  }

  String? _string(Map<String, dynamic> values, String key) {
    return values[key]?.toString();
  }

  bool _boolean(Map<String, dynamic> values, String key) {
    final value = values[key];
    return value == true || value == 1 || value == '1' || value == 'true';
  }

  String? _taskId(Map<String, dynamic> event) {
    final raw = event['extras'];
    if (raw is Map) return raw['taskId'] as String?;
    if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return decoded['taskId'] as String?;
      } catch (_) {
        return event['taskId'] as String?;
      }
    }
    return event['taskId'] as String?;
  }
}
