import 'dart:io';

import '../api/api_client.dart';

class AnalyticsClient {
  AnalyticsClient(this._api);
  final ApiClient _api;

  Future<void> record(
    String eventName, {
    String? householdId,
    Map<String, String>? properties,
  }) async {
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/telemetry/events',
        data: {
          'eventName': eventName,
          'householdId': ?householdId,
          'platform': Platform.isIOS ? 'IOS' : 'ANDROID',
          'appVersion': '1.0.0',
          'occurredAt': DateTime.now().toUtc().toIso8601String(),
          'properties': ?properties,
        },
      );
    } catch (_) {
      // Telemetry must never block a care operation.
    }
  }
}
