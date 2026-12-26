import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/sync/sync_lifecycle.dart';
import '../core/notifications/notification_lifecycle.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class HepetApp extends ConsumerWidget {
  const HepetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: '和宠',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: ThemeMode.system,
    locale: const Locale('zh', 'CN'),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('zh', 'CN')],
    routerConfig: ref.watch(routerProvider),
    builder: (context, child) => NotificationLifecycle(
      child: SyncLifecycle(child: child ?? const SizedBox.shrink()),
    ),
  );
}
