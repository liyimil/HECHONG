import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hepet/core/database/app_database.dart';

void main() {
  test('v1缓存升级后保留任务并新增记录语义列', () async {
    final executor = NativeDatabase.memory(
      setup: (database) {
        database.execute('''
          CREATE TABLE local_tasks (
            id TEXT NOT NULL PRIMARY KEY,
            household_id TEXT NOT NULL,
            pet_id TEXT NOT NULL,
            pet_name TEXT NOT NULL,
            name TEXT NOT NULL,
            task_type TEXT NOT NULL,
            risk_level TEXT NOT NULL,
            status TEXT NOT NULL,
            display_status TEXT NOT NULL,
            version INTEGER NOT NULL,
            scheduled_start_at INTEGER NOT NULL,
            scheduled_end_at INTEGER NOT NULL,
            latest_record_id TEXT NULL,
            actor_name TEXT NULL,
            performed_at INTEGER NULL,
            pending_sync INTEGER NOT NULL DEFAULT 0,
            cached_at INTEGER NOT NULL
          )
        ''');
        database.execute('''
          INSERT INTO local_tasks (
            id, household_id, pet_id, pet_name, name, task_type,
            risk_level, status, display_status, version,
            scheduled_start_at, scheduled_end_at, latest_record_id,
            actor_name, performed_at, pending_sync, cached_at
          ) VALUES (
            'task-1', 'household-1', 'pet-1', '团子', '早餐', 'FEEDING',
            'MEDIUM', 'COMPLETED', 'COMPLETED', 2,
            0, 3600000000, 'record-1', '妈妈', 1800000000, 0, 0
          )
        ''');
        database.execute('PRAGMA user_version = 1');
      },
    );
    final database = AppDatabase(executor);
    addTearDown(database.close);

    final task = await database.select(database.localTasks).getSingle();
    expect(task.id, 'task-1');
    expect(task.latestRecordId, 'record-1');
    expect(task.actorName, '妈妈');
    expect(task.latestRecordType, isNull);
    expect(task.primaryRecordId, isNull);
    expect(task.primaryRecordType, isNull);
    expect(task.primaryActorName, isNull);
    expect(task.primaryPerformedAt, isNull);
    expect(task.medicationSnapshotJson, isNull);

    final columns = await database
        .customSelect('PRAGMA table_info(local_tasks)')
        .get();
    final columnNames = columns
        .map((column) => column.read<String>('name'))
        .toSet();
    expect(
      columnNames,
      containsAll({
        'latest_record_type',
        'medication_snapshot_json',
        'primary_record_id',
        'primary_record_type',
        'primary_actor_name',
        'primary_performed_at',
      }),
    );
  });
}
