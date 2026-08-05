import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/login_page.dart';
import '../features/household/presentation/setup_page.dart';
import '../features/household/presentation/join_page.dart';
import '../features/legal/presentation/legal_document_page.dart';
import '../features/notifications/presentation/notification_action_page.dart';
import '../features/pets/presentation/pets_page.dart';
import '../features/plans/presentation/create_plan_page.dart';
import '../features/plans/presentation/manage_plans_page.dart';
import '../features/purchases/presentation/premium_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/settings/presentation/notification_settings_page.dart';
import '../features/settings/presentation/devices_page.dart';
import '../features/timeline/presentation/timeline_page.dart';
import '../features/today/presentation/today_page.dart';
import '../shared/widgets/app_shell.dart';
import '../shared/widgets/splash_page.dart';

final routerProvider = Provider<GoRouter>(
  (ref) => GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SplashPage()),
      GoRoute(
        path: '/login',
        builder: (context, state) =>
            LoginPage(inviteToken: state.uri.queryParameters['inviteToken']),
      ),
      GoRoute(
        path: '/join',
        builder: (context, state) => JoinPage(
          token: state.uri.queryParameters['token'],
          initialCode: state.uri.queryParameters['code'],
        ),
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) =>
            const LegalDocumentPage(document: LegalDocument.privacy),
      ),
      GoRoute(
        path: '/terms',
        builder: (context, state) =>
            const LegalDocumentPage(document: LegalDocument.terms),
      ),
      GoRoute(
        path: '/notification-action',
        builder: (context, state) {
          final query = state.uri.queryParameters;
          return NotificationActionPage(
            action: query['action'],
            householdId: query['householdId'],
            notificationId: query['notificationId'],
            taskId: query['taskId'],
            taskVersion: int.tryParse(query['taskVersion'] ?? ''),
            requiresConfirmation: query['requiresConfirmation'] == 'true',
          );
        },
      ),
      GoRoute(path: '/setup', builder: (context, state) => const SetupPage()),
      GoRoute(
        path: '/plans/new',
        builder: (context, state) => const CreatePlanPage(),
      ),
      GoRoute(
        path: '/plans',
        builder: (context, state) => const ManagePlansPage(),
      ),
      GoRoute(
        path: '/premium',
        builder: (context, state) => const PremiumPage(),
      ),
      GoRoute(
        path: '/devices',
        builder: (context, state) => const DevicesPage(),
      ),
      GoRoute(
        path: '/notification-settings',
        builder: (context, state) => const NotificationSettingsPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (context, state) => TodayPage(
                  highlightedTaskId: state.uri.queryParameters['taskId'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/timeline',
                builder: (context, state) => const TimelinePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/pets',
                builder: (context, state) => const PetsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsPage(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('页面不可用')),
      body: Center(child: Text(state.error?.toString() ?? '无法打开该页面')),
    ),
  ),
);
