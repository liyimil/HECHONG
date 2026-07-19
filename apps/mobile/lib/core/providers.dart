import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/api_client.dart';
import 'analytics/analytics_client.dart';
import 'auth/session_store.dart';
import 'database/app_database.dart';

final sessionStoreProvider = Provider<SessionStore>((ref) => SessionStore());
final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(ref.watch(sessionStoreProvider)),
);
final analyticsProvider = Provider<AnalyticsClient>(
  (ref) => AnalyticsClient(ref.watch(apiClientProvider)),
);
final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final sessionProvider = AsyncNotifierProvider<SessionController, Session?>(
  SessionController.new,
);

class SessionController extends AsyncNotifier<Session?> {
  @override
  Future<Session?> build() => ref.read(sessionStoreProvider).read();

  Future<void> save(Session session) async {
    await ref.read(sessionStoreProvider).write(session);
    state = AsyncData(session);
  }

  Future<void> selectHousehold(String householdId) async {
    final current = state.value;
    if (current == null) return;
    await save(current.copyWith(householdId: householdId));
  }

  Future<void> clearHouseholdSelection() async {
    final current = state.value;
    if (current == null) return;
    await save(current.withoutHousehold());
  }

  Future<void> clear() async {
    await ref.read(sessionStoreProvider).clear();
    await ref.read(databaseProvider).clearAllBusinessData();
    state = const AsyncData(null);
  }
}
