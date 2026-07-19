import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';

class PurchaseConfiguration {
  const PurchaseConfiguration({
    required this.appAccountToken,
    required this.productIds,
  });
  final String appAccountToken;
  final Set<String> productIds;
}

class PurchaseRepository {
  PurchaseRepository(this._api);
  final ApiClient _api;

  Future<PurchaseConfiguration> configuration(String householdId) async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>(
        '/households/$householdId/purchases/configuration',
      );
      final data = response.data!;
      final products = (data['products']! as List<dynamic>)
          .cast<Map<String, dynamic>>();
      return PurchaseConfiguration(
        appAccountToken: data['appAccountToken']! as String,
        productIds: products
            .map((item) => item['externalId']! as String)
            .toSet(),
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<void> verifyApple(String householdId, String signedTransaction) async {
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/households/$householdId/purchases/apple/verify',
        data: {
          'requestId': const Uuid().v4(),
          'signedTransaction': signedTransaction,
        },
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }
}
