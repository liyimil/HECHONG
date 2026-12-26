import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as paths;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class LocalHouseholds extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get role => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalPets extends Table {
  TextColumn get id => text()();
  TextColumn get householdId => text()();
  TextColumn get name => text()();
  TextColumn get species => text()();
  TextColumn get avatarUrl => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalTasks extends Table {
  TextColumn get id => text()();
  TextColumn get householdId => text()();
  TextColumn get petId => text()();
  TextColumn get petName => text()();
  TextColumn get name => text()();
  TextColumn get taskType => text()();
  TextColumn get riskLevel => text()();
  TextColumn get medicationSnapshotJson => text().nullable()();
  TextColumn get status => text()();
  TextColumn get displayStatus => text()();
  IntColumn get version => integer()();
  DateTimeColumn get scheduledStartAt => dateTime()();
  DateTimeColumn get scheduledEndAt => dateTime()();
  TextColumn get latestRecordId => text().nullable()();
  TextColumn get latestRecordType => text().nullable()();
  TextColumn get actorName => text().nullable()();
  DateTimeColumn get performedAt => dateTime().nullable()();
  TextColumn get primaryRecordId => text().nullable()();
  TextColumn get primaryRecordType => text().nullable()();
  TextColumn get primaryActorName => text().nullable()();
  DateTimeColumn get primaryPerformedAt => dateTime().nullable()();
  BoolColumn get pendingSync => boolean().withDefault(const Constant(false))();
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalRecords extends Table {
  TextColumn get id => text()();
  TextColumn get householdId => text()();
  TextColumn get taskId => text()();
  TextColumn get type => text()();
  TextColumn get actorName => text().nullable()();
  DateTimeColumn get performedAt => dateTime()();
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class LocalMutations extends Table {
  TextColumn get requestId => text()();
  TextColumn get householdId => text()();
  TextColumn get resourceId => text()();
  TextColumn get kind => text()();
  TextColumn get payloadJson => text()();
  TextColumn get state => text().withDefault(const Constant('PENDING'))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastErrorCode => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {requestId};
}

class SyncCursors extends Table {
  TextColumn get householdId => text()();
  TextColumn get cursor => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {householdId};
}

class LocalNotificationPreferences extends Table {
  TextColumn get scopeKey => text()();
  TextColumn get householdId => text()();
  BoolColumn get enabled => boolean()();
  IntColumn get version => integer()();

  @override
  Set<Column<Object>> get primaryKey => {scopeKey};
}

@DriftDatabase(
  tables: [
    LocalHouseholds,
    LocalPets,
    LocalTasks,
    LocalRecords,
    LocalMutations,
    SyncCursors,
    LocalNotificationPreferences,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.addColumn(localTasks, localTasks.latestRecordType);
        await migrator.addColumn(localTasks, localTasks.primaryRecordId);
        await migrator.addColumn(localTasks, localTasks.primaryRecordType);
        await migrator.addColumn(localTasks, localTasks.primaryActorName);
        await migrator.addColumn(localTasks, localTasks.primaryPerformedAt);
      }
      if (from < 3) {
        await migrator.addColumn(localTasks, localTasks.medicationSnapshotJson);
      }
    },
  );

  Future<List<LocalTask>> cachedTasks(String householdId, {String? petId}) {
    final query = select(localTasks)
      ..where((row) => row.householdId.equals(householdId))
      ..orderBy([(row) => OrderingTerm.asc(row.scheduledStartAt)]);
    if (petId != null) query.where((row) => row.petId.equals(petId));
    return query.get();
  }

  Stream<List<LocalTask>> watchTasks(String householdId, {String? petId}) {
    final query = select(localTasks)
      ..where((row) => row.householdId.equals(householdId))
      ..orderBy([(row) => OrderingTerm.asc(row.scheduledStartAt)]);
    if (petId != null) query.where((row) => row.petId.equals(petId));
    return query.watch();
  }

  Future<String> readCursor(String householdId) async {
    final row = await (select(
      syncCursors,
    )..where((item) => item.householdId.equals(householdId))).getSingleOrNull();
    return row?.cursor ?? '0';
  }

  Future<void> writeCursor(String householdId, String cursor) =>
      into(syncCursors).insertOnConflictUpdate(
        SyncCursorsCompanion.insert(
          householdId: householdId,
          cursor: cursor,
          updatedAt: DateTime.now(),
        ),
      );

  Future<void> clearHousehold(String householdId) => transaction(() async {
    await (delete(
      localMutations,
    )..where((row) => row.householdId.equals(householdId))).go();
    await (delete(
      localRecords,
    )..where((row) => row.householdId.equals(householdId))).go();
    await (delete(
      localTasks,
    )..where((row) => row.householdId.equals(householdId))).go();
    await (delete(
      localPets,
    )..where((row) => row.householdId.equals(householdId))).go();
    await (delete(
      syncCursors,
    )..where((row) => row.householdId.equals(householdId))).go();
    await (delete(
      localNotificationPreferences,
    )..where((row) => row.householdId.equals(householdId))).go();
    await (delete(
      localHouseholds,
    )..where((row) => row.id.equals(householdId))).go();
  });

  Future<void> clearAllBusinessData() => transaction(() async {
    await delete(localMutations).go();
    await delete(localRecords).go();
    await delete(localTasks).go();
    await delete(localPets).go();
    await delete(syncCursors).go();
    await delete(localNotificationPreferences).go();
    await delete(localHouseholds).go();
  });

  static LazyDatabase _open() => LazyDatabase(() async {
    final directory = await getApplicationSupportDirectory();
    return NativeDatabase.createInBackground(
      File(paths.join(directory.path, 'hepet.sqlite')),
    );
  });
}
