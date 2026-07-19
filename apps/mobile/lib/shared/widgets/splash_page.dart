import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';

class SplashPage extends ConsumerWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    session.whenData((value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        context.go(
          value == null
              ? '/login'
              : value.householdId == null
              ? '/setup'
              : '/today',
        );
      });
    });
    return Scaffold(
      body: Center(
        child: Semantics(
          label: '和宠正在启动',
          child: const CircularProgressIndicator(),
        ),
      ),
    );
  }
}
