import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/database/app_database.dart';

void main() {
  test('离线队列关闭并重开数据库后保留原 requestId 和状态', () async {
    final directory = await Directory.systemTemp.createTemp(
      'hepet-offline-queue-',
    );
    final file = File('${directory.path}${Platform.pathSeparator}queue.sqlite');
    const requestId = '11111111-1111-4111-8111-111111111111';
    const householdId = '22222222-2222-4222-8222-222222222222';
    const taskId = '33333333-3333-4333-8333-333333333333';
    final performedAt = DateTime.utc(2026, 7, 18, 8, 3);

    final first = AppDatabase(NativeDatabase(file));
    await first
        .into(first.localMutations)
        .insert(
          LocalMutationsCompanion.insert(
            requestId: requestId,
            householdId: householdId,
            resourceId: taskId,
            kind: 'COMPLETE_TASK',
            payloadJson: jsonEncode({
              'requestId': requestId,
              'expectedVersion': 1,
              'performedAt': performedAt.toIso8601String(),
              'source': 'OFFLINE',
            }),
            state: const Value('PENDING'),
            createdAt: performedAt,
          ),
        );
    await first.close();

    final reopened = AppDatabase(NativeDatabase(file));
    final stored = await reopened.select(reopened.localMutations).getSingle();
    expect(stored.requestId, requestId);
    expect(stored.state, 'PENDING');
    expect(
      (jsonDecode(stored.payloadJson) as Map<String, dynamic>)['requestId'],
      requestId,
    );
    await reopened.close();
    await directory.delete(recursive: true);
  });
}
