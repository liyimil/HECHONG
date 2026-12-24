import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/auth/session_store.dart';
import 'package:hepet/core/providers.dart';
import 'package:hepet/features/auth/auth_providers.dart';
import 'package:hepet/features/household/data/household_repository.dart';
import 'package:hepet/features/settings/presentation/active_invitations_page.dart';
import 'package:mocktail/mocktail.dart';

class _Store extends Mock implements SessionStore {}

class _Repository extends Mock implements HouseholdRepository {}

void main() {
  testWidgets('撤销前可返回，确认后重新读取家庭有效邀请', (tester) async {
    final store = _Store();
    final repository = _Repository();
    when(() => store.read()).thenAnswer(
      (_) async => const Session(
        userId: 'user',
        deviceId: 'device',
        accessToken: 'access',
        refreshToken: 'refresh',
        householdId: 'family',
      ),
    );
    final invitation = ActiveInvitation.fromJson({
      'id': 'invite',
      'createdBy': {'nickname': '小明'},
      'role': 'MEMBER',
      'createdAt': '2026-12-24T04:00:00Z',
      'expiresAt': '2026-12-25T04:00:00Z',
      'maxUses': 3,
      'usedCount': 1,
    });
    var revoked = false;
    when(
      () => repository.activeInvitations('family'),
    ).thenAnswer((_) async => revoked ? [] : [invitation]);
    when(() => repository.revokeInvitation('family', 'invite')).thenAnswer((
      _,
    ) async {
      revoked = true;
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionStoreProvider.overrideWithValue(store),
          householdRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: ActiveInvitationsPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('剩余 2 次'), findsOneWidget);
    for (final action in ['返回', '确认撤销']) {
      await tester.tap(find.text('撤销'));
      await tester.pumpAndSettle();
      expect(revoked, isFalse);
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
    }
    expect(find.text('暂无有效邀请'), findsOneWidget);
    verify(() => repository.revokeInvitation('family', 'invite')).called(1);
  });
}
