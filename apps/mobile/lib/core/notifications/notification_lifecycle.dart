import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../providers.dart';
import 'notification_coordinator.dart';

final notificationCoordinatorProvider = Provider<NotificationCoordinator>((
  ref,
) {
  return NotificationCoordinator(
    api: ref.watch(apiClientProvider),
    sessions: ref.watch(sessionStoreProvider),
    onOpenTask: (taskId) {
      final suffix = taskId == null
          ? ''
          : '?taskId=${Uri.encodeQueryComponent(taskId)}';
      ref.read(routerProvider).go('/today$suffix');
    },
    onPermissionResult: (granted) async {
      final session = await ref.read(sessionProvider.future);
      await ref
          .read(analyticsProvider)
          .record(
            'NOTIFICATION_PERMISSION_RESULT',
            householdId: session?.householdId,
            properties: {'permissionResult': granted ? 'GRANTED' : 'DENIED'},
          );
    },
    onActionCompleted: (outcome) async {
      final session = await ref.read(sessionProvider.future);
      await ref
          .read(analyticsProvider)
          .record(
            'NOTIFICATION_ACTION_COMPLETED',
            householdId: session?.householdId,
            properties: {'outcome': outcome},
          );
    },
  );
});

class NotificationLifecycle extends ConsumerStatefulWidget {
  const NotificationLifecycle({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<NotificationLifecycle> createState() =>
      _NotificationLifecycleState();
}

class _NotificationLifecycleState extends ConsumerState<NotificationLifecycle> {
  bool started = false;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider).value;
    if (session != null && !started) {
      started = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref.read(notificationCoordinatorProvider).initializeIfEnabled(),
      );
    }
    if (session == null) started = false;
    return widget.child;
  }
}
