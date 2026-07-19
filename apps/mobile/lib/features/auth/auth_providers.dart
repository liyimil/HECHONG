import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../household/data/household_repository.dart';
import 'data/auth_repository.dart';
import 'data/external_auth_client.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);
final householdRepositoryProvider = Provider<HouseholdRepository>(
  (ref) => HouseholdRepository(ref.watch(apiClientProvider)),
);
final externalAuthClientProvider = Provider<ExternalAuthClient>(
  (ref) => ExternalAuthClient(ref.watch(authRepositoryProvider)),
);
