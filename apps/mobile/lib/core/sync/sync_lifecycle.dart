import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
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
    flushPending: ref.watch(todayRepositoryProvider).flushPending,
    onDataChanged: () {
      ref.invalidate(todayControllerProvider);
      ref.invalidate(timelineControllerProvider);
    },
    onAccessRevoked: (householdId) async {
      await ref.read(databaseProvider).clearHousehold(householdId);
      if (ref.mounted &&
          ref.read(sessionProvider).value?.householdId == householdId) {
        await ref.read(sessionProvider.notifier).clearHouseholdSelection();
      }
    },
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

final networkChangesProvider = StreamProvider<List<ConnectivityResult>>(
  (ref) => Connectivity().onConnectivityChanged,
);

class SyncLifecycle extends ConsumerStatefulWidget {
  const SyncLifecycle({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<SyncLifecycle> createState() => _SyncLifecycleState();
}

class _SyncLifecycleState extends ConsumerState<SyncLifecycle>
    with WidgetsBindingObserver {
  Timer? _retry;

  void _watchQueue() {
    _retry?.cancel();
    _retry = Timer.periodic(const Duration(seconds: 30), (_) {
      ref.read(syncCoordinatorProvider).retryPending();
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _watchQueue();
  }

  @override
  void dispose() {
    _retry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _watchQueue();
      ref.read(syncCoordinatorProvider).pull();
    } else {
      _retry?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider).value;
    final coordinator = ref.watch(syncCoordinatorProvider);
    ref.listen(networkChangesProvider, (_, next) {
      if (next.value?.any((type) => type != ConnectivityResult.none) == true) {
        coordinator.pull();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => coordinator.bind(session),
    );
    return widget.child;
  }
}
