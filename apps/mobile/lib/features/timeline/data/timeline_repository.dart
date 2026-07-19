import '../../../core/api/api_client.dart';
import 'timeline_models.dart';

class TimelineRepository {
  TimelineRepository(this._api);
  final ApiClient _api;

  Future<TimelinePage> load(String householdId, {String? cursor}) async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>(
        '/households/$householdId/timeline',
        queryParameters: {'cursor': ?cursor, 'limit': 30},
      );
      return TimelinePage.fromJson(response.data!);
    } catch (error) {
      throw _api.mapError(error);
    }
  }
}
