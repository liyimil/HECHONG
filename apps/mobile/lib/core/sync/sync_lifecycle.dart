import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/timeline/timeline_controller.dart';
import '../../features/today/today_controller.dart';
import '../providers.dart';
import 'sync_coordinator.dart';

final syncCoordinatorProvider = Provider<SyncCoordinator>((ref) {
  final coordinator = SyncCoordinator(
    api: ref.watch(apiClientProvider),
    database: ref.watch(databaseProvider),
    onDataChanged: () {
      ref.invalidate(todayControllerProvider);
      ref.invalidate(timelineControllerProvider);
    },
    onAccessRevoked: (householdId) async {
      await ref.read(databaseProvider).clearHousehold(householdId);
      await ref.read(sessionProvider.notifier).clearHouseholdSelection();
    },
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

class SyncLifecycle extends ConsumerStatefulWidget {
  const SyncLifecycle({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<SyncLifecycle> createState() => _SyncLifecycleState();
}

class _SyncLifecycleState extends ConsumerState<SyncLifecycle>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(syncCoordinatorProvider).pull();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider).value;
    final coordinator = ref.watch(syncCoordinatorProvider);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => coordinator.bind(session),
    );
    return widget.child;
  }
}
