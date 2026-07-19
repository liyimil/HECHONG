import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'data/timeline_models.dart';
import 'data/timeline_repository.dart';

final timelineRepositoryProvider = Provider<TimelineRepository>(
  (ref) => TimelineRepository(ref.watch(apiClientProvider)),
);
final timelineControllerProvider =
    AsyncNotifierProvider<TimelineController, TimelinePage>(
      TimelineController.new,
    );

class TimelineController extends AsyncNotifier<TimelinePage> {
  @override
  Future<TimelinePage> build() async {
    final session = await ref.watch(sessionProvider.future);
    if (session?.householdId == null) throw StateError('尚未选择家庭');
    return ref.read(timelineRepositoryProvider).load(session!.householdId!);
  }

  Future<void> refresh() async => state = await AsyncValue.guard(build);

  Future<void> loadMore() async {
    final current = state.value;
    if (current?.nextCursor == null) return;
    final session = await ref.read(sessionProvider.future);
    final next = await ref
        .read(timelineRepositoryProvider)
        .load(session!.householdId!, cursor: current!.nextCursor);
    state = AsyncData(
      TimelinePage(
        items: [...current.items, ...next.items],
        nextCursor: next.nextCursor,
        historyScope: next.historyScope,
      ),
    );
  }
}
