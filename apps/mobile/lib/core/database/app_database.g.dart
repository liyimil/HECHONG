// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $LocalHouseholdsTable extends LocalHouseholds
    with TableInfo<$LocalHouseholdsTable, LocalHousehold> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalHouseholdsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, role, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_households';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalHousehold> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    } else if (isInserting) {
      context.missing(_roleMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalHousehold map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalHousehold(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalHouseholdsTable createAlias(String alias) {
    return $LocalHouseholdsTable(attachedDatabase, alias);
  }
}

class LocalHousehold extends DataClass implements Insertable<LocalHousehold> {
  final String id;
  final String name;
  final String role;
  final DateTime updatedAt;
  const LocalHousehold({
    required this.id,
    required this.name,
    required this.role,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['role'] = Variable<String>(role);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalHouseholdsCompanion toCompanion(bool nullToAbsent) {
    return LocalHouseholdsCompanion(
      id: Value(id),
      name: Value(name),
      role: Value(role),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalHousehold.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalHousehold(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      role: serializer.fromJson<String>(json['role']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'role': serializer.toJson<String>(role),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalHousehold copyWith({
    String? id,
    String? name,
    String? role,
    DateTime? updatedAt,
  }) => LocalHousehold(
    id: id ?? this.id,
    name: name ?? this.name,
    role: role ?? this.role,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalHousehold copyWithCompanion(LocalHouseholdsCompanion data) {
    return LocalHousehold(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      role: data.role.present ? data.role.value : this.role,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalHousehold(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('role: $role, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, role, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalHousehold &&
          other.id == this.id &&
          other.name == this.name &&
          other.role == this.role &&
          other.updatedAt == this.updatedAt);
}

class LocalHouseholdsCompanion extends UpdateCompanion<LocalHousehold> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> role;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalHouseholdsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.role = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalHouseholdsCompanion.insert({
    required String id,
    required String name,
    required String role,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       role = Value(role),
       updatedAt = Value(updatedAt);
  static Insertable<LocalHousehold> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? role,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (role != null) 'role': role,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalHouseholdsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? role,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalHouseholdsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalHouseholdsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('role: $role, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalPetsTable extends LocalPets
    with TableInfo<$LocalPetsTable, LocalPet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalPetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _speciesMeta = const VerificationMeta(
    'species',
  );
  @override
  late final GeneratedColumn<String> species = GeneratedColumn<String>(
    'species',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _avatarUrlMeta = const VerificationMeta(
    'avatarUrl',
  );
  @override
  late final GeneratedColumn<String> avatarUrl = GeneratedColumn<String>(
    'avatar_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    householdId,
    name,
    species,
    avatarUrl,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_pets';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPet> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('species')) {
      context.handle(
        _speciesMeta,
        species.isAcceptableOrUnknown(data['species']!, _speciesMeta),
      );
    } else if (isInserting) {
      context.missing(_speciesMeta);
    }
    if (data.containsKey('avatar_url')) {
      context.handle(
        _avatarUrlMeta,
        avatarUrl.isAcceptableOrUnknown(data['avatar_url']!, _avatarUrlMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalPet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPet(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      species: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}species'],
      )!,
      avatarUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}avatar_url'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalPetsTable createAlias(String alias) {
    return $LocalPetsTable(attachedDatabase, alias);
  }
}

class LocalPet extends DataClass implements Insertable<LocalPet> {
  final String id;
  final String householdId;
  final String name;
  final String species;
  final String? avatarUrl;
  final DateTime updatedAt;
  const LocalPet({
    required this.id,
    required this.householdId,
    required this.name,
    required this.species,
    this.avatarUrl,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['household_id'] = Variable<String>(householdId);
    map['name'] = Variable<String>(name);
    map['species'] = Variable<String>(species);
    if (!nullToAbsent || avatarUrl != null) {
      map['avatar_url'] = Variable<String>(avatarUrl);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalPetsCompanion toCompanion(bool nullToAbsent) {
    return LocalPetsCompanion(
      id: Value(id),
      householdId: Value(householdId),
      name: Value(name),
      species: Value(species),
      avatarUrl: avatarUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(avatarUrl),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalPet.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPet(
      id: serializer.fromJson<String>(json['id']),
      householdId: serializer.fromJson<String>(json['householdId']),
      name: serializer.fromJson<String>(json['name']),
      species: serializer.fromJson<String>(json['species']),
      avatarUrl: serializer.fromJson<String?>(json['avatarUrl']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'householdId': serializer.toJson<String>(householdId),
      'name': serializer.toJson<String>(name),
      'species': serializer.toJson<String>(species),
      'avatarUrl': serializer.toJson<String?>(avatarUrl),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalPet copyWith({
    String? id,
    String? householdId,
    String? name,
    String? species,
    Value<String?> avatarUrl = const Value.absent(),
    DateTime? updatedAt,
  }) => LocalPet(
    id: id ?? this.id,
    householdId: householdId ?? this.householdId,
    name: name ?? this.name,
    species: species ?? this.species,
    avatarUrl: avatarUrl.present ? avatarUrl.value : this.avatarUrl,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalPet copyWithCompanion(LocalPetsCompanion data) {
    return LocalPet(
      id: data.id.present ? data.id.value : this.id,
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      name: data.name.present ? data.name.value : this.name,
      species: data.species.present ? data.species.value : this.species,
      avatarUrl: data.avatarUrl.present ? data.avatarUrl.value : this.avatarUrl,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPet(')
          ..write('id: $id, ')
          ..write('householdId: $householdId, ')
          ..write('name: $name, ')
          ..write('species: $species, ')
          ..write('avatarUrl: $avatarUrl, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, householdId, name, species, avatarUrl, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPet &&
          other.id == this.id &&
          other.householdId == this.householdId &&
          other.name == this.name &&
          other.species == this.species &&
          other.avatarUrl == this.avatarUrl &&
          other.updatedAt == this.updatedAt);
}

class LocalPetsCompanion extends UpdateCompanion<LocalPet> {
  final Value<String> id;
  final Value<String> householdId;
  final Value<String> name;
  final Value<String> species;
  final Value<String?> avatarUrl;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalPetsCompanion({
    this.id = const Value.absent(),
    this.householdId = const Value.absent(),
    this.name = const Value.absent(),
    this.species = const Value.absent(),
    this.avatarUrl = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalPetsCompanion.insert({
    required String id,
    required String householdId,
    required String name,
    required String species,
    this.avatarUrl = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       householdId = Value(householdId),
       name = Value(name),
       species = Value(species),
       updatedAt = Value(updatedAt);
  static Insertable<LocalPet> custom({
    Expression<String>? id,
    Expression<String>? householdId,
    Expression<String>? name,
    Expression<String>? species,
    Expression<String>? avatarUrl,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (householdId != null) 'household_id': householdId,
      if (name != null) 'name': name,
      if (species != null) 'species': species,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalPetsCompanion copyWith({
    Value<String>? id,
    Value<String>? householdId,
    Value<String>? name,
    Value<String>? species,
    Value<String?>? avatarUrl,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalPetsCompanion(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      name: name ?? this.name,
      species: species ?? this.species,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (species.present) {
      map['species'] = Variable<String>(species.value);
    }
    if (avatarUrl.present) {
      map['avatar_url'] = Variable<String>(avatarUrl.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalPetsCompanion(')
          ..write('id: $id, ')
          ..write('householdId: $householdId, ')
          ..write('name: $name, ')
          ..write('species: $species, ')
          ..write('avatarUrl: $avatarUrl, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalTasksTable extends LocalTasks
    with TableInfo<$LocalTasksTable, LocalTask> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalTasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _petIdMeta = const VerificationMeta('petId');
  @override
  late final GeneratedColumn<String> petId = GeneratedColumn<String>(
    'pet_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _petNameMeta = const VerificationMeta(
    'petName',
  );
  @override
  late final GeneratedColumn<String> petName = GeneratedColumn<String>(
    'pet_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _taskTypeMeta = const VerificationMeta(
    'taskType',
  );
  @override
  late final GeneratedColumn<String> taskType = GeneratedColumn<String>(
    'task_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _riskLevelMeta = const VerificationMeta(
    'riskLevel',
  );
  @override
  late final GeneratedColumn<String> riskLevel = GeneratedColumn<String>(
    'risk_level',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _medicationSnapshotJsonMeta =
      const VerificationMeta('medicationSnapshotJson');
  @override
  late final GeneratedColumn<String> medicationSnapshotJson =
      GeneratedColumn<String>(
        'medication_snapshot_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayStatusMeta = const VerificationMeta(
    'displayStatus',
  );
  @override
  late final GeneratedColumn<String> displayStatus = GeneratedColumn<String>(
    'display_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scheduledStartAtMeta = const VerificationMeta(
    'scheduledStartAt',
  );
  @override
  late final GeneratedColumn<DateTime> scheduledStartAt =
      GeneratedColumn<DateTime>(
        'scheduled_start_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _scheduledEndAtMeta = const VerificationMeta(
    'scheduledEndAt',
  );
  @override
  late final GeneratedColumn<DateTime> scheduledEndAt =
      GeneratedColumn<DateTime>(
        'scheduled_end_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _latestRecordIdMeta = const VerificationMeta(
    'latestRecordId',
  );
  @override
  late final GeneratedColumn<String> latestRecordId = GeneratedColumn<String>(
    'latest_record_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _latestRecordTypeMeta = const VerificationMeta(
    'latestRecordType',
  );
  @override
  late final GeneratedColumn<String> latestRecordType = GeneratedColumn<String>(
    'latest_record_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _actorNameMeta = const VerificationMeta(
    'actorName',
  );
  @override
  late final GeneratedColumn<String> actorName = GeneratedColumn<String>(
    'actor_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _performedAtMeta = const VerificationMeta(
    'performedAt',
  );
  @override
  late final GeneratedColumn<DateTime> performedAt = GeneratedColumn<DateTime>(
    'performed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _primaryRecordIdMeta = const VerificationMeta(
    'primaryRecordId',
  );
  @override
  late final GeneratedColumn<String> primaryRecordId = GeneratedColumn<String>(
    'primary_record_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _primaryRecordTypeMeta = const VerificationMeta(
    'primaryRecordType',
  );
  @override
  late final GeneratedColumn<String> primaryRecordType =
      GeneratedColumn<String>(
        'primary_record_type',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _primaryActorNameMeta = const VerificationMeta(
    'primaryActorName',
  );
  @override
  late final GeneratedColumn<String> primaryActorName = GeneratedColumn<String>(
    'primary_actor_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _primaryPerformedAtMeta =
      const VerificationMeta('primaryPerformedAt');
  @override
  late final GeneratedColumn<DateTime> primaryPerformedAt =
      GeneratedColumn<DateTime>(
        'primary_performed_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _pendingSyncMeta = const VerificationMeta(
    'pendingSync',
  );
  @override
  late final GeneratedColumn<bool> pendingSync = GeneratedColumn<bool>(
    'pending_sync',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pending_sync" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _cachedAtMeta = const VerificationMeta(
    'cachedAt',
  );
  @override
  late final GeneratedColumn<DateTime> cachedAt = GeneratedColumn<DateTime>(
    'cached_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    householdId,
    petId,
    petName,
    name,
    taskType,
    riskLevel,
    medicationSnapshotJson,
    status,
    displayStatus,
    version,
    scheduledStartAt,
    scheduledEndAt,
    latestRecordId,
    latestRecordType,
    actorName,
    performedAt,
    primaryRecordId,
    primaryRecordType,
    primaryActorName,
    primaryPerformedAt,
    pendingSync,
    cachedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_tasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalTask> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('pet_id')) {
      context.handle(
        _petIdMeta,
        petId.isAcceptableOrUnknown(data['pet_id']!, _petIdMeta),
      );
    } else if (isInserting) {
      context.missing(_petIdMeta);
    }
    if (data.containsKey('pet_name')) {
      context.handle(
        _petNameMeta,
        petName.isAcceptableOrUnknown(data['pet_name']!, _petNameMeta),
      );
    } else if (isInserting) {
      context.missing(_petNameMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('task_type')) {
      context.handle(
        _taskTypeMeta,
        taskType.isAcceptableOrUnknown(data['task_type']!, _taskTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_taskTypeMeta);
    }
    if (data.containsKey('risk_level')) {
      context.handle(
        _riskLevelMeta,
        riskLevel.isAcceptableOrUnknown(data['risk_level']!, _riskLevelMeta),
      );
    } else if (isInserting) {
      context.missing(_riskLevelMeta);
    }
    if (data.containsKey('medication_snapshot_json')) {
      context.handle(
        _medicationSnapshotJsonMeta,
        medicationSnapshotJson.isAcceptableOrUnknown(
          data['medication_snapshot_json']!,
          _medicationSnapshotJsonMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('display_status')) {
      context.handle(
        _displayStatusMeta,
        displayStatus.isAcceptableOrUnknown(
          data['display_status']!,
          _displayStatusMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_displayStatusMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('scheduled_start_at')) {
      context.handle(
        _scheduledStartAtMeta,
        scheduledStartAt.isAcceptableOrUnknown(
          data['scheduled_start_at']!,
          _scheduledStartAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduledStartAtMeta);
    }
    if (data.containsKey('scheduled_end_at')) {
      context.handle(
        _scheduledEndAtMeta,
        scheduledEndAt.isAcceptableOrUnknown(
          data['scheduled_end_at']!,
          _scheduledEndAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduledEndAtMeta);
    }
    if (data.containsKey('latest_record_id')) {
      context.handle(
        _latestRecordIdMeta,
        latestRecordId.isAcceptableOrUnknown(
          data['latest_record_id']!,
          _latestRecordIdMeta,
        ),
      );
    }
    if (data.containsKey('latest_record_type')) {
      context.handle(
        _latestRecordTypeMeta,
        latestRecordType.isAcceptableOrUnknown(
          data['latest_record_type']!,
          _latestRecordTypeMeta,
        ),
      );
    }
    if (data.containsKey('actor_name')) {
      context.handle(
        _actorNameMeta,
        actorName.isAcceptableOrUnknown(data['actor_name']!, _actorNameMeta),
      );
    }
    if (data.containsKey('performed_at')) {
      context.handle(
        _performedAtMeta,
        performedAt.isAcceptableOrUnknown(
          data['performed_at']!,
          _performedAtMeta,
        ),
      );
    }
    if (data.containsKey('primary_record_id')) {
      context.handle(
        _primaryRecordIdMeta,
        primaryRecordId.isAcceptableOrUnknown(
          data['primary_record_id']!,
          _primaryRecordIdMeta,
        ),
      );
    }
    if (data.containsKey('primary_record_type')) {
      context.handle(
        _primaryRecordTypeMeta,
        primaryRecordType.isAcceptableOrUnknown(
          data['primary_record_type']!,
          _primaryRecordTypeMeta,
        ),
      );
    }
    if (data.containsKey('primary_actor_name')) {
      context.handle(
        _primaryActorNameMeta,
        primaryActorName.isAcceptableOrUnknown(
          data['primary_actor_name']!,
          _primaryActorNameMeta,
        ),
      );
    }
    if (data.containsKey('primary_performed_at')) {
      context.handle(
        _primaryPerformedAtMeta,
        primaryPerformedAt.isAcceptableOrUnknown(
          data['primary_performed_at']!,
          _primaryPerformedAtMeta,
        ),
      );
    }
    if (data.containsKey('pending_sync')) {
      context.handle(
        _pendingSyncMeta,
        pendingSync.isAcceptableOrUnknown(
          data['pending_sync']!,
          _pendingSyncMeta,
        ),
      );
    }
    if (data.containsKey('cached_at')) {
      context.handle(
        _cachedAtMeta,
        cachedAt.isAcceptableOrUnknown(data['cached_at']!, _cachedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_cachedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalTask map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalTask(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      petId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pet_id'],
      )!,
      petName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pet_name'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      taskType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_type'],
      )!,
      riskLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}risk_level'],
      )!,
      medicationSnapshotJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}medication_snapshot_json'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      displayStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_status'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      scheduledStartAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}scheduled_start_at'],
      )!,
      scheduledEndAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}scheduled_end_at'],
      )!,
      latestRecordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}latest_record_id'],
      ),
      latestRecordType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}latest_record_type'],
      ),
      actorName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}actor_name'],
      ),
      performedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}performed_at'],
      ),
      primaryRecordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}primary_record_id'],
      ),
      primaryRecordType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}primary_record_type'],
      ),
      primaryActorName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}primary_actor_name'],
      ),
      primaryPerformedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}primary_performed_at'],
      ),
      pendingSync: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pending_sync'],
      )!,
      cachedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}cached_at'],
      )!,
    );
  }

  @override
  $LocalTasksTable createAlias(String alias) {
    return $LocalTasksTable(attachedDatabase, alias);
  }
}

class LocalTask extends DataClass implements Insertable<LocalTask> {
  final String id;
  final String householdId;
  final String petId;
  final String petName;
  final String name;
  final String taskType;
  final String riskLevel;
  final String? medicationSnapshotJson;
  final String status;
  final String displayStatus;
  final int version;
  final DateTime scheduledStartAt;
  final DateTime scheduledEndAt;
  final String? latestRecordId;
  final String? latestRecordType;
  final String? actorName;
  final DateTime? performedAt;
  final String? primaryRecordId;
  final String? primaryRecordType;
  final String? primaryActorName;
  final DateTime? primaryPerformedAt;
  final bool pendingSync;
  final DateTime cachedAt;
  const LocalTask({
    required this.id,
    required this.householdId,
    required this.petId,
    required this.petName,
    required this.name,
    required this.taskType,
    required this.riskLevel,
    this.medicationSnapshotJson,
    required this.status,
    required this.displayStatus,
    required this.version,
    required this.scheduledStartAt,
    required this.scheduledEndAt,
    this.latestRecordId,
    this.latestRecordType,
    this.actorName,
    this.performedAt,
    this.primaryRecordId,
    this.primaryRecordType,
    this.primaryActorName,
    this.primaryPerformedAt,
    required this.pendingSync,
    required this.cachedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['household_id'] = Variable<String>(householdId);
    map['pet_id'] = Variable<String>(petId);
    map['pet_name'] = Variable<String>(petName);
    map['name'] = Variable<String>(name);
    map['task_type'] = Variable<String>(taskType);
    map['risk_level'] = Variable<String>(riskLevel);
    if (!nullToAbsent || medicationSnapshotJson != null) {
      map['medication_snapshot_json'] = Variable<String>(
        medicationSnapshotJson,
      );
    }
    map['status'] = Variable<String>(status);
    map['display_status'] = Variable<String>(displayStatus);
    map['version'] = Variable<int>(version);
    map['scheduled_start_at'] = Variable<DateTime>(scheduledStartAt);
    map['scheduled_end_at'] = Variable<DateTime>(scheduledEndAt);
    if (!nullToAbsent || latestRecordId != null) {
      map['latest_record_id'] = Variable<String>(latestRecordId);
    }
    if (!nullToAbsent || latestRecordType != null) {
      map['latest_record_type'] = Variable<String>(latestRecordType);
    }
    if (!nullToAbsent || actorName != null) {
      map['actor_name'] = Variable<String>(actorName);
    }
    if (!nullToAbsent || performedAt != null) {
      map['performed_at'] = Variable<DateTime>(performedAt);
    }
    if (!nullToAbsent || primaryRecordId != null) {
      map['primary_record_id'] = Variable<String>(primaryRecordId);
    }
    if (!nullToAbsent || primaryRecordType != null) {
      map['primary_record_type'] = Variable<String>(primaryRecordType);
    }
    if (!nullToAbsent || primaryActorName != null) {
      map['primary_actor_name'] = Variable<String>(primaryActorName);
    }
    if (!nullToAbsent || primaryPerformedAt != null) {
      map['primary_performed_at'] = Variable<DateTime>(primaryPerformedAt);
    }
    map['pending_sync'] = Variable<bool>(pendingSync);
    map['cached_at'] = Variable<DateTime>(cachedAt);
    return map;
  }

  LocalTasksCompanion toCompanion(bool nullToAbsent) {
    return LocalTasksCompanion(
      id: Value(id),
      householdId: Value(householdId),
      petId: Value(petId),
      petName: Value(petName),
      name: Value(name),
      taskType: Value(taskType),
      riskLevel: Value(riskLevel),
      medicationSnapshotJson: medicationSnapshotJson == null && nullToAbsent
          ? const Value.absent()
          : Value(medicationSnapshotJson),
      status: Value(status),
      displayStatus: Value(displayStatus),
      version: Value(version),
      scheduledStartAt: Value(scheduledStartAt),
      scheduledEndAt: Value(scheduledEndAt),
      latestRecordId: latestRecordId == null && nullToAbsent
          ? const Value.absent()
          : Value(latestRecordId),
      latestRecordType: latestRecordType == null && nullToAbsent
          ? const Value.absent()
          : Value(latestRecordType),
      actorName: actorName == null && nullToAbsent
          ? const Value.absent()
          : Value(actorName),
      performedAt: performedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(performedAt),
      primaryRecordId: primaryRecordId == null && nullToAbsent
          ? const Value.absent()
          : Value(primaryRecordId),
      primaryRecordType: primaryRecordType == null && nullToAbsent
          ? const Value.absent()
          : Value(primaryRecordType),
      primaryActorName: primaryActorName == null && nullToAbsent
          ? const Value.absent()
          : Value(primaryActorName),
      primaryPerformedAt: primaryPerformedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(primaryPerformedAt),
      pendingSync: Value(pendingSync),
      cachedAt: Value(cachedAt),
    );
  }

  factory LocalTask.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalTask(
      id: serializer.fromJson<String>(json['id']),
      householdId: serializer.fromJson<String>(json['householdId']),
      petId: serializer.fromJson<String>(json['petId']),
      petName: serializer.fromJson<String>(json['petName']),
      name: serializer.fromJson<String>(json['name']),
      taskType: serializer.fromJson<String>(json['taskType']),
      riskLevel: serializer.fromJson<String>(json['riskLevel']),
      medicationSnapshotJson: serializer.fromJson<String?>(
        json['medicationSnapshotJson'],
      ),
      status: serializer.fromJson<String>(json['status']),
      displayStatus: serializer.fromJson<String>(json['displayStatus']),
      version: serializer.fromJson<int>(json['version']),
      scheduledStartAt: serializer.fromJson<DateTime>(json['scheduledStartAt']),
      scheduledEndAt: serializer.fromJson<DateTime>(json['scheduledEndAt']),
      latestRecordId: serializer.fromJson<String?>(json['latestRecordId']),
      latestRecordType: serializer.fromJson<String?>(json['latestRecordType']),
      actorName: serializer.fromJson<String?>(json['actorName']),
      performedAt: serializer.fromJson<DateTime?>(json['performedAt']),
      primaryRecordId: serializer.fromJson<String?>(json['primaryRecordId']),
      primaryRecordType: serializer.fromJson<String?>(
        json['primaryRecordType'],
      ),
      primaryActorName: serializer.fromJson<String?>(json['primaryActorName']),
      primaryPerformedAt: serializer.fromJson<DateTime?>(
        json['primaryPerformedAt'],
      ),
      pendingSync: serializer.fromJson<bool>(json['pendingSync']),
      cachedAt: serializer.fromJson<DateTime>(json['cachedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'householdId': serializer.toJson<String>(householdId),
      'petId': serializer.toJson<String>(petId),
      'petName': serializer.toJson<String>(petName),
      'name': serializer.toJson<String>(name),
      'taskType': serializer.toJson<String>(taskType),
      'riskLevel': serializer.toJson<String>(riskLevel),
      'medicationSnapshotJson': serializer.toJson<String?>(
        medicationSnapshotJson,
      ),
      'status': serializer.toJson<String>(status),
      'displayStatus': serializer.toJson<String>(displayStatus),
      'version': serializer.toJson<int>(version),
      'scheduledStartAt': serializer.toJson<DateTime>(scheduledStartAt),
      'scheduledEndAt': serializer.toJson<DateTime>(scheduledEndAt),
      'latestRecordId': serializer.toJson<String?>(latestRecordId),
      'latestRecordType': serializer.toJson<String?>(latestRecordType),
      'actorName': serializer.toJson<String?>(actorName),
      'performedAt': serializer.toJson<DateTime?>(performedAt),
      'primaryRecordId': serializer.toJson<String?>(primaryRecordId),
      'primaryRecordType': serializer.toJson<String?>(primaryRecordType),
      'primaryActorName': serializer.toJson<String?>(primaryActorName),
      'primaryPerformedAt': serializer.toJson<DateTime?>(primaryPerformedAt),
      'pendingSync': serializer.toJson<bool>(pendingSync),
      'cachedAt': serializer.toJson<DateTime>(cachedAt),
    };
  }

  LocalTask copyWith({
    String? id,
    String? householdId,
    String? petId,
    String? petName,
    String? name,
    String? taskType,
    String? riskLevel,
    Value<String?> medicationSnapshotJson = const Value.absent(),
    String? status,
    String? displayStatus,
    int? version,
    DateTime? scheduledStartAt,
    DateTime? scheduledEndAt,
    Value<String?> latestRecordId = const Value.absent(),
    Value<String?> latestRecordType = const Value.absent(),
    Value<String?> actorName = const Value.absent(),
    Value<DateTime?> performedAt = const Value.absent(),
    Value<String?> primaryRecordId = const Value.absent(),
    Value<String?> primaryRecordType = const Value.absent(),
    Value<String?> primaryActorName = const Value.absent(),
    Value<DateTime?> primaryPerformedAt = const Value.absent(),
    bool? pendingSync,
    DateTime? cachedAt,
  }) => LocalTask(
    id: id ?? this.id,
    householdId: householdId ?? this.householdId,
    petId: petId ?? this.petId,
    petName: petName ?? this.petName,
    name: name ?? this.name,
    taskType: taskType ?? this.taskType,
    riskLevel: riskLevel ?? this.riskLevel,
    medicationSnapshotJson: medicationSnapshotJson.present
        ? medicationSnapshotJson.value
        : this.medicationSnapshotJson,
    status: status ?? this.status,
    displayStatus: displayStatus ?? this.displayStatus,
    version: version ?? this.version,
    scheduledStartAt: scheduledStartAt ?? this.scheduledStartAt,
    scheduledEndAt: scheduledEndAt ?? this.scheduledEndAt,
    latestRecordId: latestRecordId.present
        ? latestRecordId.value
        : this.latestRecordId,
    latestRecordType: latestRecordType.present
        ? latestRecordType.value
        : this.latestRecordType,
    actorName: actorName.present ? actorName.value : this.actorName,
    performedAt: performedAt.present ? performedAt.value : this.performedAt,
    primaryRecordId: primaryRecordId.present
        ? primaryRecordId.value
        : this.primaryRecordId,
    primaryRecordType: primaryRecordType.present
        ? primaryRecordType.value
        : this.primaryRecordType,
    primaryActorName: primaryActorName.present
        ? primaryActorName.value
        : this.primaryActorName,
    primaryPerformedAt: primaryPerformedAt.present
        ? primaryPerformedAt.value
        : this.primaryPerformedAt,
    pendingSync: pendingSync ?? this.pendingSync,
    cachedAt: cachedAt ?? this.cachedAt,
  );
  LocalTask copyWithCompanion(LocalTasksCompanion data) {
    return LocalTask(
      id: data.id.present ? data.id.value : this.id,
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      petId: data.petId.present ? data.petId.value : this.petId,
      petName: data.petName.present ? data.petName.value : this.petName,
      name: data.name.present ? data.name.value : this.name,
      taskType: data.taskType.present ? data.taskType.value : this.taskType,
      riskLevel: data.riskLevel.present ? data.riskLevel.value : this.riskLevel,
      medicationSnapshotJson: data.medicationSnapshotJson.present
          ? data.medicationSnapshotJson.value
          : this.medicationSnapshotJson,
      status: data.status.present ? data.status.value : this.status,
      displayStatus: data.displayStatus.present
          ? data.displayStatus.value
          : this.displayStatus,
      version: data.version.present ? data.version.value : this.version,
      scheduledStartAt: data.scheduledStartAt.present
          ? data.scheduledStartAt.value
          : this.scheduledStartAt,
      scheduledEndAt: data.scheduledEndAt.present
          ? data.scheduledEndAt.value
          : this.scheduledEndAt,
      latestRecordId: data.latestRecordId.present
          ? data.latestRecordId.value
          : this.latestRecordId,
      latestRecordType: data.latestRecordType.present
          ? data.latestRecordType.value
          : this.latestRecordType,
      actorName: data.actorName.present ? data.actorName.value : this.actorName,
      performedAt: data.performedAt.present
          ? data.performedAt.value
          : this.performedAt,
      primaryRecordId: data.primaryRecordId.present
          ? data.primaryRecordId.value
          : this.primaryRecordId,
      primaryRecordType: data.primaryRecordType.present
          ? data.primaryRecordType.value
          : this.primaryRecordType,
      primaryActorName: data.primaryActorName.present
          ? data.primaryActorName.value
          : this.primaryActorName,
      primaryPerformedAt: data.primaryPerformedAt.present
          ? data.primaryPerformedAt.value
          : this.primaryPerformedAt,
      pendingSync: data.pendingSync.present
          ? data.pendingSync.value
          : this.pendingSync,
      cachedAt: data.cachedAt.present ? data.cachedAt.value : this.cachedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalTask(')
          ..write('id: $id, ')
          ..write('householdId: $householdId, ')
          ..write('petId: $petId, ')
          ..write('petName: $petName, ')
          ..write('name: $name, ')
          ..write('taskType: $taskType, ')
          ..write('riskLevel: $riskLevel, ')
          ..write('medicationSnapshotJson: $medicationSnapshotJson, ')
          ..write('status: $status, ')
          ..write('displayStatus: $displayStatus, ')
          ..write('version: $version, ')
          ..write('scheduledStartAt: $scheduledStartAt, ')
          ..write('scheduledEndAt: $scheduledEndAt, ')
          ..write('latestRecordId: $latestRecordId, ')
          ..write('latestRecordType: $latestRecordType, ')
          ..write('actorName: $actorName, ')
          ..write('performedAt: $performedAt, ')
          ..write('primaryRecordId: $primaryRecordId, ')
          ..write('primaryRecordType: $primaryRecordType, ')
          ..write('primaryActorName: $primaryActorName, ')
          ..write('primaryPerformedAt: $primaryPerformedAt, ')
          ..write('pendingSync: $pendingSync, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    householdId,
    petId,
    petName,
    name,
    taskType,
    riskLevel,
    medicationSnapshotJson,
    status,
    displayStatus,
    version,
    scheduledStartAt,
    scheduledEndAt,
    latestRecordId,
    latestRecordType,
    actorName,
    performedAt,
    primaryRecordId,
    primaryRecordType,
    primaryActorName,
    primaryPerformedAt,
    pendingSync,
    cachedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalTask &&
          other.id == this.id &&
          other.householdId == this.householdId &&
          other.petId == this.petId &&
          other.petName == this.petName &&
          other.name == this.name &&
          other.taskType == this.taskType &&
          other.riskLevel == this.riskLevel &&
          other.medicationSnapshotJson == this.medicationSnapshotJson &&
          other.status == this.status &&
          other.displayStatus == this.displayStatus &&
          other.version == this.version &&
          other.scheduledStartAt == this.scheduledStartAt &&
          other.scheduledEndAt == this.scheduledEndAt &&
          other.latestRecordId == this.latestRecordId &&
          other.latestRecordType == this.latestRecordType &&
          other.actorName == this.actorName &&
          other.performedAt == this.performedAt &&
          other.primaryRecordId == this.primaryRecordId &&
          other.primaryRecordType == this.primaryRecordType &&
          other.primaryActorName == this.primaryActorName &&
          other.primaryPerformedAt == this.primaryPerformedAt &&
          other.pendingSync == this.pendingSync &&
          other.cachedAt == this.cachedAt);
}

class LocalTasksCompanion extends UpdateCompanion<LocalTask> {
  final Value<String> id;
  final Value<String> householdId;
  final Value<String> petId;
  final Value<String> petName;
  final Value<String> name;
  final Value<String> taskType;
  final Value<String> riskLevel;
  final Value<String?> medicationSnapshotJson;
  final Value<String> status;
  final Value<String> displayStatus;
  final Value<int> version;
  final Value<DateTime> scheduledStartAt;
  final Value<DateTime> scheduledEndAt;
  final Value<String?> latestRecordId;
  final Value<String?> latestRecordType;
  final Value<String?> actorName;
  final Value<DateTime?> performedAt;
  final Value<String?> primaryRecordId;
  final Value<String?> primaryRecordType;
  final Value<String?> primaryActorName;
  final Value<DateTime?> primaryPerformedAt;
  final Value<bool> pendingSync;
  final Value<DateTime> cachedAt;
  final Value<int> rowid;
  const LocalTasksCompanion({
    this.id = const Value.absent(),
    this.householdId = const Value.absent(),
    this.petId = const Value.absent(),
    this.petName = const Value.absent(),
    this.name = const Value.absent(),
    this.taskType = const Value.absent(),
    this.riskLevel = const Value.absent(),
    this.medicationSnapshotJson = const Value.absent(),
    this.status = const Value.absent(),
    this.displayStatus = const Value.absent(),
    this.version = const Value.absent(),
    this.scheduledStartAt = const Value.absent(),
    this.scheduledEndAt = const Value.absent(),
    this.latestRecordId = const Value.absent(),
    this.latestRecordType = const Value.absent(),
    this.actorName = const Value.absent(),
    this.performedAt = const Value.absent(),
    this.primaryRecordId = const Value.absent(),
    this.primaryRecordType = const Value.absent(),
    this.primaryActorName = const Value.absent(),
    this.primaryPerformedAt = const Value.absent(),
    this.pendingSync = const Value.absent(),
    this.cachedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalTasksCompanion.insert({
    required String id,
    required String householdId,
    required String petId,
    required String petName,
    required String name,
    required String taskType,
    required String riskLevel,
    this.medicationSnapshotJson = const Value.absent(),
    required String status,
    required String displayStatus,
    required int version,
    required DateTime scheduledStartAt,
    required DateTime scheduledEndAt,
    this.latestRecordId = const Value.absent(),
    this.latestRecordType = const Value.absent(),
    this.actorName = const Value.absent(),
    this.performedAt = const Value.absent(),
    this.primaryRecordId = const Value.absent(),
    this.primaryRecordType = const Value.absent(),
    this.primaryActorName = const Value.absent(),
    this.primaryPerformedAt = const Value.absent(),
    this.pendingSync = const Value.absent(),
    required DateTime cachedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       householdId = Value(householdId),
       petId = Value(petId),
       petName = Value(petName),
       name = Value(name),
       taskType = Value(taskType),
       riskLevel = Value(riskLevel),
       status = Value(status),
       displayStatus = Value(displayStatus),
       version = Value(version),
       scheduledStartAt = Value(scheduledStartAt),
       scheduledEndAt = Value(scheduledEndAt),
       cachedAt = Value(cachedAt);
  static Insertable<LocalTask> custom({
    Expression<String>? id,
    Expression<String>? householdId,
    Expression<String>? petId,
    Expression<String>? petName,
    Expression<String>? name,
    Expression<String>? taskType,
    Expression<String>? riskLevel,
    Expression<String>? medicationSnapshotJson,
    Expression<String>? status,
    Expression<String>? displayStatus,
    Expression<int>? version,
    Expression<DateTime>? scheduledStartAt,
    Expression<DateTime>? scheduledEndAt,
    Expression<String>? latestRecordId,
    Expression<String>? latestRecordType,
    Expression<String>? actorName,
    Expression<DateTime>? performedAt,
    Expression<String>? primaryRecordId,
    Expression<String>? primaryRecordType,
    Expression<String>? primaryActorName,
    Expression<DateTime>? primaryPerformedAt,
    Expression<bool>? pendingSync,
    Expression<DateTime>? cachedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (householdId != null) 'household_id': householdId,
      if (petId != null) 'pet_id': petId,
      if (petName != null) 'pet_name': petName,
      if (name != null) 'name': name,
      if (taskType != null) 'task_type': taskType,
      if (riskLevel != null) 'risk_level': riskLevel,
      if (medicationSnapshotJson != null)
        'medication_snapshot_json': medicationSnapshotJson,
      if (status != null) 'status': status,
      if (displayStatus != null) 'display_status': displayStatus,
      if (version != null) 'version': version,
      if (scheduledStartAt != null) 'scheduled_start_at': scheduledStartAt,
      if (scheduledEndAt != null) 'scheduled_end_at': scheduledEndAt,
      if (latestRecordId != null) 'latest_record_id': latestRecordId,
      if (latestRecordType != null) 'latest_record_type': latestRecordType,
      if (actorName != null) 'actor_name': actorName,
      if (performedAt != null) 'performed_at': performedAt,
      if (primaryRecordId != null) 'primary_record_id': primaryRecordId,
      if (primaryRecordType != null) 'primary_record_type': primaryRecordType,
      if (primaryActorName != null) 'primary_actor_name': primaryActorName,
      if (primaryPerformedAt != null)
        'primary_performed_at': primaryPerformedAt,
      if (pendingSync != null) 'pending_sync': pendingSync,
      if (cachedAt != null) 'cached_at': cachedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalTasksCompanion copyWith({
    Value<String>? id,
    Value<String>? householdId,
    Value<String>? petId,
    Value<String>? petName,
    Value<String>? name,
    Value<String>? taskType,
    Value<String>? riskLevel,
    Value<String?>? medicationSnapshotJson,
    Value<String>? status,
    Value<String>? displayStatus,
    Value<int>? version,
    Value<DateTime>? scheduledStartAt,
    Value<DateTime>? scheduledEndAt,
    Value<String?>? latestRecordId,
    Value<String?>? latestRecordType,
    Value<String?>? actorName,
    Value<DateTime?>? performedAt,
    Value<String?>? primaryRecordId,
    Value<String?>? primaryRecordType,
    Value<String?>? primaryActorName,
    Value<DateTime?>? primaryPerformedAt,
    Value<bool>? pendingSync,
    Value<DateTime>? cachedAt,
    Value<int>? rowid,
  }) {
    return LocalTasksCompanion(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      petId: petId ?? this.petId,
      petName: petName ?? this.petName,
      name: name ?? this.name,
      taskType: taskType ?? this.taskType,
      riskLevel: riskLevel ?? this.riskLevel,
      medicationSnapshotJson:
          medicationSnapshotJson ?? this.medicationSnapshotJson,
      status: status ?? this.status,
      displayStatus: displayStatus ?? this.displayStatus,
      version: version ?? this.version,
      scheduledStartAt: scheduledStartAt ?? this.scheduledStartAt,
      scheduledEndAt: scheduledEndAt ?? this.scheduledEndAt,
      latestRecordId: latestRecordId ?? this.latestRecordId,
      latestRecordType: latestRecordType ?? this.latestRecordType,
      actorName: actorName ?? this.actorName,
      performedAt: performedAt ?? this.performedAt,
      primaryRecordId: primaryRecordId ?? this.primaryRecordId,
      primaryRecordType: primaryRecordType ?? this.primaryRecordType,
      primaryActorName: primaryActorName ?? this.primaryActorName,
      primaryPerformedAt: primaryPerformedAt ?? this.primaryPerformedAt,
      pendingSync: pendingSync ?? this.pendingSync,
      cachedAt: cachedAt ?? this.cachedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (petId.present) {
      map['pet_id'] = Variable<String>(petId.value);
    }
    if (petName.present) {
      map['pet_name'] = Variable<String>(petName.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (taskType.present) {
      map['task_type'] = Variable<String>(taskType.value);
    }
    if (riskLevel.present) {
      map['risk_level'] = Variable<String>(riskLevel.value);
    }
    if (medicationSnapshotJson.present) {
      map['medication_snapshot_json'] = Variable<String>(
        medicationSnapshotJson.value,
      );
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (displayStatus.present) {
      map['display_status'] = Variable<String>(displayStatus.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (scheduledStartAt.present) {
      map['scheduled_start_at'] = Variable<DateTime>(scheduledStartAt.value);
    }
    if (scheduledEndAt.present) {
      map['scheduled_end_at'] = Variable<DateTime>(scheduledEndAt.value);
    }
    if (latestRecordId.present) {
      map['latest_record_id'] = Variable<String>(latestRecordId.value);
    }
    if (latestRecordType.present) {
      map['latest_record_type'] = Variable<String>(latestRecordType.value);
    }
    if (actorName.present) {
      map['actor_name'] = Variable<String>(actorName.value);
    }
    if (performedAt.present) {
      map['performed_at'] = Variable<DateTime>(performedAt.value);
    }
    if (primaryRecordId.present) {
      map['primary_record_id'] = Variable<String>(primaryRecordId.value);
    }
    if (primaryRecordType.present) {
      map['primary_record_type'] = Variable<String>(primaryRecordType.value);
    }
    if (primaryActorName.present) {
      map['primary_actor_name'] = Variable<String>(primaryActorName.value);
    }
    if (primaryPerformedAt.present) {
      map['primary_performed_at'] = Variable<DateTime>(
        primaryPerformedAt.value,
      );
    }
    if (pendingSync.present) {
      map['pending_sync'] = Variable<bool>(pendingSync.value);
    }
    if (cachedAt.present) {
      map['cached_at'] = Variable<DateTime>(cachedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalTasksCompanion(')
          ..write('id: $id, ')
          ..write('householdId: $householdId, ')
          ..write('petId: $petId, ')
          ..write('petName: $petName, ')
          ..write('name: $name, ')
          ..write('taskType: $taskType, ')
          ..write('riskLevel: $riskLevel, ')
          ..write('medicationSnapshotJson: $medicationSnapshotJson, ')
          ..write('status: $status, ')
          ..write('displayStatus: $displayStatus, ')
          ..write('version: $version, ')
          ..write('scheduledStartAt: $scheduledStartAt, ')
          ..write('scheduledEndAt: $scheduledEndAt, ')
          ..write('latestRecordId: $latestRecordId, ')
          ..write('latestRecordType: $latestRecordType, ')
          ..write('actorName: $actorName, ')
          ..write('performedAt: $performedAt, ')
          ..write('primaryRecordId: $primaryRecordId, ')
          ..write('primaryRecordType: $primaryRecordType, ')
          ..write('primaryActorName: $primaryActorName, ')
          ..write('primaryPerformedAt: $primaryPerformedAt, ')
          ..write('pendingSync: $pendingSync, ')
          ..write('cachedAt: $cachedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalRecordsTable extends LocalRecords
    with TableInfo<$LocalRecordsTable, LocalRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actorNameMeta = const VerificationMeta(
    'actorName',
  );
  @override
  late final GeneratedColumn<String> actorName = GeneratedColumn<String>(
    'actor_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _performedAtMeta = const VerificationMeta(
    'performedAt',
  );
  @override
  late final GeneratedColumn<DateTime> performedAt = GeneratedColumn<DateTime>(
    'performed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cachedAtMeta = const VerificationMeta(
    'cachedAt',
  );
  @override
  late final GeneratedColumn<DateTime> cachedAt = GeneratedColumn<DateTime>(
    'cached_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    householdId,
    taskId,
    type,
    actorName,
    performedAt,
    cachedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('task_id')) {
      context.handle(
        _taskIdMeta,
        taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta),
      );
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('actor_name')) {
      context.handle(
        _actorNameMeta,
        actorName.isAcceptableOrUnknown(data['actor_name']!, _actorNameMeta),
      );
    }
    if (data.containsKey('performed_at')) {
      context.handle(
        _performedAtMeta,
        performedAt.isAcceptableOrUnknown(
          data['performed_at']!,
          _performedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_performedAtMeta);
    }
    if (data.containsKey('cached_at')) {
      context.handle(
        _cachedAtMeta,
        cachedAt.isAcceptableOrUnknown(data['cached_at']!, _cachedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_cachedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      taskId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}task_id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      actorName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}actor_name'],
      ),
      performedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}performed_at'],
      )!,
      cachedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}cached_at'],
      )!,
    );
  }

  @override
  $LocalRecordsTable createAlias(String alias) {
    return $LocalRecordsTable(attachedDatabase, alias);
  }
}

class LocalRecord extends DataClass implements Insertable<LocalRecord> {
  final String id;
  final String householdId;
  final String taskId;
  final String type;
  final String? actorName;
  final DateTime performedAt;
  final DateTime cachedAt;
  const LocalRecord({
    required this.id,
    required this.householdId,
    required this.taskId,
    required this.type,
    this.actorName,
    required this.performedAt,
    required this.cachedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['household_id'] = Variable<String>(householdId);
    map['task_id'] = Variable<String>(taskId);
    map['type'] = Variable<String>(type);
    if (!nullToAbsent || actorName != null) {
      map['actor_name'] = Variable<String>(actorName);
    }
    map['performed_at'] = Variable<DateTime>(performedAt);
    map['cached_at'] = Variable<DateTime>(cachedAt);
    return map;
  }

  LocalRecordsCompanion toCompanion(bool nullToAbsent) {
    return LocalRecordsCompanion(
      id: Value(id),
      householdId: Value(householdId),
      taskId: Value(taskId),
      type: Value(type),
      actorName: actorName == null && nullToAbsent
          ? const Value.absent()
          : Value(actorName),
      performedAt: Value(performedAt),
      cachedAt: Value(cachedAt),
    );
  }

  factory LocalRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalRecord(
      id: serializer.fromJson<String>(json['id']),
      householdId: serializer.fromJson<String>(json['householdId']),
      taskId: serializer.fromJson<String>(json['taskId']),
      type: serializer.fromJson<String>(json['type']),
      actorName: serializer.fromJson<String?>(json['actorName']),
      performedAt: serializer.fromJson<DateTime>(json['performedAt']),
      cachedAt: serializer.fromJson<DateTime>(json['cachedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'householdId': serializer.toJson<String>(householdId),
      'taskId': serializer.toJson<String>(taskId),
      'type': serializer.toJson<String>(type),
      'actorName': serializer.toJson<String?>(actorName),
      'performedAt': serializer.toJson<DateTime>(performedAt),
      'cachedAt': serializer.toJson<DateTime>(cachedAt),
    };
  }

  LocalRecord copyWith({
    String? id,
    String? householdId,
    String? taskId,
    String? type,
    Value<String?> actorName = const Value.absent(),
    DateTime? performedAt,
    DateTime? cachedAt,
  }) => LocalRecord(
    id: id ?? this.id,
    householdId: householdId ?? this.householdId,
    taskId: taskId ?? this.taskId,
    type: type ?? this.type,
    actorName: actorName.present ? actorName.value : this.actorName,
    performedAt: performedAt ?? this.performedAt,
    cachedAt: cachedAt ?? this.cachedAt,
  );
  LocalRecord copyWithCompanion(LocalRecordsCompanion data) {
    return LocalRecord(
      id: data.id.present ? data.id.value : this.id,
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      type: data.type.present ? data.type.value : this.type,
      actorName: data.actorName.present ? data.actorName.value : this.actorName,
      performedAt: data.performedAt.present
          ? data.performedAt.value
          : this.performedAt,
      cachedAt: data.cachedAt.present ? data.cachedAt.value : this.cachedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalRecord(')
          ..write('id: $id, ')
          ..write('householdId: $householdId, ')
          ..write('taskId: $taskId, ')
          ..write('type: $type, ')
          ..write('actorName: $actorName, ')
          ..write('performedAt: $performedAt, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    householdId,
    taskId,
    type,
    actorName,
    performedAt,
    cachedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalRecord &&
          other.id == this.id &&
          other.householdId == this.householdId &&
          other.taskId == this.taskId &&
          other.type == this.type &&
          other.actorName == this.actorName &&
          other.performedAt == this.performedAt &&
          other.cachedAt == this.cachedAt);
}

class LocalRecordsCompanion extends UpdateCompanion<LocalRecord> {
  final Value<String> id;
  final Value<String> householdId;
  final Value<String> taskId;
  final Value<String> type;
  final Value<String?> actorName;
  final Value<DateTime> performedAt;
  final Value<DateTime> cachedAt;
  final Value<int> rowid;
  const LocalRecordsCompanion({
    this.id = const Value.absent(),
    this.householdId = const Value.absent(),
    this.taskId = const Value.absent(),
    this.type = const Value.absent(),
    this.actorName = const Value.absent(),
    this.performedAt = const Value.absent(),
    this.cachedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalRecordsCompanion.insert({
    required String id,
    required String householdId,
    required String taskId,
    required String type,
    this.actorName = const Value.absent(),
    required DateTime performedAt,
    required DateTime cachedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       householdId = Value(householdId),
       taskId = Value(taskId),
       type = Value(type),
       performedAt = Value(performedAt),
       cachedAt = Value(cachedAt);
  static Insertable<LocalRecord> custom({
    Expression<String>? id,
    Expression<String>? householdId,
    Expression<String>? taskId,
    Expression<String>? type,
    Expression<String>? actorName,
    Expression<DateTime>? performedAt,
    Expression<DateTime>? cachedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (householdId != null) 'household_id': householdId,
      if (taskId != null) 'task_id': taskId,
      if (type != null) 'type': type,
      if (actorName != null) 'actor_name': actorName,
      if (performedAt != null) 'performed_at': performedAt,
      if (cachedAt != null) 'cached_at': cachedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalRecordsCompanion copyWith({
    Value<String>? id,
    Value<String>? householdId,
    Value<String>? taskId,
    Value<String>? type,
    Value<String?>? actorName,
    Value<DateTime>? performedAt,
    Value<DateTime>? cachedAt,
    Value<int>? rowid,
  }) {
    return LocalRecordsCompanion(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      taskId: taskId ?? this.taskId,
      type: type ?? this.type,
      actorName: actorName ?? this.actorName,
      performedAt: performedAt ?? this.performedAt,
      cachedAt: cachedAt ?? this.cachedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (actorName.present) {
      map['actor_name'] = Variable<String>(actorName.value);
    }
    if (performedAt.present) {
      map['performed_at'] = Variable<DateTime>(performedAt.value);
    }
    if (cachedAt.present) {
      map['cached_at'] = Variable<DateTime>(cachedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalRecordsCompanion(')
          ..write('id: $id, ')
          ..write('householdId: $householdId, ')
          ..write('taskId: $taskId, ')
          ..write('type: $type, ')
          ..write('actorName: $actorName, ')
          ..write('performedAt: $performedAt, ')
          ..write('cachedAt: $cachedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalMutationsTable extends LocalMutations
    with TableInfo<$LocalMutationsTable, LocalMutation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalMutationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _requestIdMeta = const VerificationMeta(
    'requestId',
  );
  @override
  late final GeneratedColumn<String> requestId = GeneratedColumn<String>(
    'request_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resourceIdMeta = const VerificationMeta(
    'resourceId',
  );
  @override
  late final GeneratedColumn<String> resourceId = GeneratedColumn<String>(
    'resource_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('PENDING'),
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorCodeMeta = const VerificationMeta(
    'lastErrorCode',
  );
  @override
  late final GeneratedColumn<String> lastErrorCode = GeneratedColumn<String>(
    'last_error_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    requestId,
    householdId,
    resourceId,
    kind,
    payloadJson,
    state,
    attempts,
    lastErrorCode,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_mutations';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalMutation> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('request_id')) {
      context.handle(
        _requestIdMeta,
        requestId.isAcceptableOrUnknown(data['request_id']!, _requestIdMeta),
      );
    } else if (isInserting) {
      context.missing(_requestIdMeta);
    }
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('resource_id')) {
      context.handle(
        _resourceIdMeta,
        resourceId.isAcceptableOrUnknown(data['resource_id']!, _resourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_resourceIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('last_error_code')) {
      context.handle(
        _lastErrorCodeMeta,
        lastErrorCode.isAcceptableOrUnknown(
          data['last_error_code']!,
          _lastErrorCodeMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {requestId};
  @override
  LocalMutation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalMutation(
      requestId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}request_id'],
      )!,
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      resourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resource_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      lastErrorCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error_code'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $LocalMutationsTable createAlias(String alias) {
    return $LocalMutationsTable(attachedDatabase, alias);
  }
}

class LocalMutation extends DataClass implements Insertable<LocalMutation> {
  final String requestId;
  final String householdId;
  final String resourceId;
  final String kind;
  final String payloadJson;
  final String state;
  final int attempts;
  final String? lastErrorCode;
  final DateTime createdAt;
  const LocalMutation({
    required this.requestId,
    required this.householdId,
    required this.resourceId,
    required this.kind,
    required this.payloadJson,
    required this.state,
    required this.attempts,
    this.lastErrorCode,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['request_id'] = Variable<String>(requestId);
    map['household_id'] = Variable<String>(householdId);
    map['resource_id'] = Variable<String>(resourceId);
    map['kind'] = Variable<String>(kind);
    map['payload_json'] = Variable<String>(payloadJson);
    map['state'] = Variable<String>(state);
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || lastErrorCode != null) {
      map['last_error_code'] = Variable<String>(lastErrorCode);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  LocalMutationsCompanion toCompanion(bool nullToAbsent) {
    return LocalMutationsCompanion(
      requestId: Value(requestId),
      householdId: Value(householdId),
      resourceId: Value(resourceId),
      kind: Value(kind),
      payloadJson: Value(payloadJson),
      state: Value(state),
      attempts: Value(attempts),
      lastErrorCode: lastErrorCode == null && nullToAbsent
          ? const Value.absent()
          : Value(lastErrorCode),
      createdAt: Value(createdAt),
    );
  }

  factory LocalMutation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalMutation(
      requestId: serializer.fromJson<String>(json['requestId']),
      householdId: serializer.fromJson<String>(json['householdId']),
      resourceId: serializer.fromJson<String>(json['resourceId']),
      kind: serializer.fromJson<String>(json['kind']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      state: serializer.fromJson<String>(json['state']),
      attempts: serializer.fromJson<int>(json['attempts']),
      lastErrorCode: serializer.fromJson<String?>(json['lastErrorCode']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'requestId': serializer.toJson<String>(requestId),
      'householdId': serializer.toJson<String>(householdId),
      'resourceId': serializer.toJson<String>(resourceId),
      'kind': serializer.toJson<String>(kind),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'state': serializer.toJson<String>(state),
      'attempts': serializer.toJson<int>(attempts),
      'lastErrorCode': serializer.toJson<String?>(lastErrorCode),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  LocalMutation copyWith({
    String? requestId,
    String? householdId,
    String? resourceId,
    String? kind,
    String? payloadJson,
    String? state,
    int? attempts,
    Value<String?> lastErrorCode = const Value.absent(),
    DateTime? createdAt,
  }) => LocalMutation(
    requestId: requestId ?? this.requestId,
    householdId: householdId ?? this.householdId,
    resourceId: resourceId ?? this.resourceId,
    kind: kind ?? this.kind,
    payloadJson: payloadJson ?? this.payloadJson,
    state: state ?? this.state,
    attempts: attempts ?? this.attempts,
    lastErrorCode: lastErrorCode.present
        ? lastErrorCode.value
        : this.lastErrorCode,
    createdAt: createdAt ?? this.createdAt,
  );
  LocalMutation copyWithCompanion(LocalMutationsCompanion data) {
    return LocalMutation(
      requestId: data.requestId.present ? data.requestId.value : this.requestId,
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      resourceId: data.resourceId.present
          ? data.resourceId.value
          : this.resourceId,
      kind: data.kind.present ? data.kind.value : this.kind,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      state: data.state.present ? data.state.value : this.state,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      lastErrorCode: data.lastErrorCode.present
          ? data.lastErrorCode.value
          : this.lastErrorCode,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalMutation(')
          ..write('requestId: $requestId, ')
          ..write('householdId: $householdId, ')
          ..write('resourceId: $resourceId, ')
          ..write('kind: $kind, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('state: $state, ')
          ..write('attempts: $attempts, ')
          ..write('lastErrorCode: $lastErrorCode, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    requestId,
    householdId,
    resourceId,
    kind,
    payloadJson,
    state,
    attempts,
    lastErrorCode,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalMutation &&
          other.requestId == this.requestId &&
          other.householdId == this.householdId &&
          other.resourceId == this.resourceId &&
          other.kind == this.kind &&
          other.payloadJson == this.payloadJson &&
          other.state == this.state &&
          other.attempts == this.attempts &&
          other.lastErrorCode == this.lastErrorCode &&
          other.createdAt == this.createdAt);
}

class LocalMutationsCompanion extends UpdateCompanion<LocalMutation> {
  final Value<String> requestId;
  final Value<String> householdId;
  final Value<String> resourceId;
  final Value<String> kind;
  final Value<String> payloadJson;
  final Value<String> state;
  final Value<int> attempts;
  final Value<String?> lastErrorCode;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const LocalMutationsCompanion({
    this.requestId = const Value.absent(),
    this.householdId = const Value.absent(),
    this.resourceId = const Value.absent(),
    this.kind = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.state = const Value.absent(),
    this.attempts = const Value.absent(),
    this.lastErrorCode = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalMutationsCompanion.insert({
    required String requestId,
    required String householdId,
    required String resourceId,
    required String kind,
    required String payloadJson,
    this.state = const Value.absent(),
    this.attempts = const Value.absent(),
    this.lastErrorCode = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : requestId = Value(requestId),
       householdId = Value(householdId),
       resourceId = Value(resourceId),
       kind = Value(kind),
       payloadJson = Value(payloadJson),
       createdAt = Value(createdAt);
  static Insertable<LocalMutation> custom({
    Expression<String>? requestId,
    Expression<String>? householdId,
    Expression<String>? resourceId,
    Expression<String>? kind,
    Expression<String>? payloadJson,
    Expression<String>? state,
    Expression<int>? attempts,
    Expression<String>? lastErrorCode,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (requestId != null) 'request_id': requestId,
      if (householdId != null) 'household_id': householdId,
      if (resourceId != null) 'resource_id': resourceId,
      if (kind != null) 'kind': kind,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (state != null) 'state': state,
      if (attempts != null) 'attempts': attempts,
      if (lastErrorCode != null) 'last_error_code': lastErrorCode,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalMutationsCompanion copyWith({
    Value<String>? requestId,
    Value<String>? householdId,
    Value<String>? resourceId,
    Value<String>? kind,
    Value<String>? payloadJson,
    Value<String>? state,
    Value<int>? attempts,
    Value<String?>? lastErrorCode,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return LocalMutationsCompanion(
      requestId: requestId ?? this.requestId,
      householdId: householdId ?? this.householdId,
      resourceId: resourceId ?? this.resourceId,
      kind: kind ?? this.kind,
      payloadJson: payloadJson ?? this.payloadJson,
      state: state ?? this.state,
      attempts: attempts ?? this.attempts,
      lastErrorCode: lastErrorCode ?? this.lastErrorCode,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (requestId.present) {
      map['request_id'] = Variable<String>(requestId.value);
    }
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (resourceId.present) {
      map['resource_id'] = Variable<String>(resourceId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (lastErrorCode.present) {
      map['last_error_code'] = Variable<String>(lastErrorCode.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalMutationsCompanion(')
          ..write('requestId: $requestId, ')
          ..write('householdId: $householdId, ')
          ..write('resourceId: $resourceId, ')
          ..write('kind: $kind, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('state: $state, ')
          ..write('attempts: $attempts, ')
          ..write('lastErrorCode: $lastErrorCode, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncCursorsTable extends SyncCursors
    with TableInfo<$SyncCursorsTable, SyncCursor> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncCursorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cursorMeta = const VerificationMeta('cursor');
  @override
  late final GeneratedColumn<String> cursor = GeneratedColumn<String>(
    'cursor',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [householdId, cursor, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_cursors';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncCursor> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('cursor')) {
      context.handle(
        _cursorMeta,
        cursor.isAcceptableOrUnknown(data['cursor']!, _cursorMeta),
      );
    } else if (isInserting) {
      context.missing(_cursorMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {householdId};
  @override
  SyncCursor map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncCursor(
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      cursor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cursor'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SyncCursorsTable createAlias(String alias) {
    return $SyncCursorsTable(attachedDatabase, alias);
  }
}

class SyncCursor extends DataClass implements Insertable<SyncCursor> {
  final String householdId;
  final String cursor;
  final DateTime updatedAt;
  const SyncCursor({
    required this.householdId,
    required this.cursor,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['household_id'] = Variable<String>(householdId);
    map['cursor'] = Variable<String>(cursor);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  SyncCursorsCompanion toCompanion(bool nullToAbsent) {
    return SyncCursorsCompanion(
      householdId: Value(householdId),
      cursor: Value(cursor),
      updatedAt: Value(updatedAt),
    );
  }

  factory SyncCursor.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncCursor(
      householdId: serializer.fromJson<String>(json['householdId']),
      cursor: serializer.fromJson<String>(json['cursor']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'householdId': serializer.toJson<String>(householdId),
      'cursor': serializer.toJson<String>(cursor),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  SyncCursor copyWith({
    String? householdId,
    String? cursor,
    DateTime? updatedAt,
  }) => SyncCursor(
    householdId: householdId ?? this.householdId,
    cursor: cursor ?? this.cursor,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SyncCursor copyWithCompanion(SyncCursorsCompanion data) {
    return SyncCursor(
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      cursor: data.cursor.present ? data.cursor.value : this.cursor,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursor(')
          ..write('householdId: $householdId, ')
          ..write('cursor: $cursor, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(householdId, cursor, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncCursor &&
          other.householdId == this.householdId &&
          other.cursor == this.cursor &&
          other.updatedAt == this.updatedAt);
}

class SyncCursorsCompanion extends UpdateCompanion<SyncCursor> {
  final Value<String> householdId;
  final Value<String> cursor;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const SyncCursorsCompanion({
    this.householdId = const Value.absent(),
    this.cursor = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncCursorsCompanion.insert({
    required String householdId,
    required String cursor,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : householdId = Value(householdId),
       cursor = Value(cursor),
       updatedAt = Value(updatedAt);
  static Insertable<SyncCursor> custom({
    Expression<String>? householdId,
    Expression<String>? cursor,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (householdId != null) 'household_id': householdId,
      if (cursor != null) 'cursor': cursor,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncCursorsCompanion copyWith({
    Value<String>? householdId,
    Value<String>? cursor,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return SyncCursorsCompanion(
      householdId: householdId ?? this.householdId,
      cursor: cursor ?? this.cursor,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (cursor.present) {
      map['cursor'] = Variable<String>(cursor.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncCursorsCompanion(')
          ..write('householdId: $householdId, ')
          ..write('cursor: $cursor, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalNotificationPreferencesTable extends LocalNotificationPreferences
    with
        TableInfo<
          $LocalNotificationPreferencesTable,
          LocalNotificationPreference
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalNotificationPreferencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scopeKeyMeta = const VerificationMeta(
    'scopeKey',
  );
  @override
  late final GeneratedColumn<String> scopeKey = GeneratedColumn<String>(
    'scope_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _householdIdMeta = const VerificationMeta(
    'householdId',
  );
  @override
  late final GeneratedColumn<String> householdId = GeneratedColumn<String>(
    'household_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    scopeKey,
    householdId,
    enabled,
    version,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_notification_preferences';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalNotificationPreference> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('scope_key')) {
      context.handle(
        _scopeKeyMeta,
        scopeKey.isAcceptableOrUnknown(data['scope_key']!, _scopeKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeKeyMeta);
    }
    if (data.containsKey('household_id')) {
      context.handle(
        _householdIdMeta,
        householdId.isAcceptableOrUnknown(
          data['household_id']!,
          _householdIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_householdIdMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    } else if (isInserting) {
      context.missing(_enabledMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scopeKey};
  @override
  LocalNotificationPreference map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalNotificationPreference(
      scopeKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope_key'],
      )!,
      householdId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}household_id'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
    );
  }

  @override
  $LocalNotificationPreferencesTable createAlias(String alias) {
    return $LocalNotificationPreferencesTable(attachedDatabase, alias);
  }
}

class LocalNotificationPreference extends DataClass
    implements Insertable<LocalNotificationPreference> {
  final String scopeKey;
  final String householdId;
  final bool enabled;
  final int version;
  const LocalNotificationPreference({
    required this.scopeKey,
    required this.householdId,
    required this.enabled,
    required this.version,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['scope_key'] = Variable<String>(scopeKey);
    map['household_id'] = Variable<String>(householdId);
    map['enabled'] = Variable<bool>(enabled);
    map['version'] = Variable<int>(version);
    return map;
  }

  LocalNotificationPreferencesCompanion toCompanion(bool nullToAbsent) {
    return LocalNotificationPreferencesCompanion(
      scopeKey: Value(scopeKey),
      householdId: Value(householdId),
      enabled: Value(enabled),
      version: Value(version),
    );
  }

  factory LocalNotificationPreference.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalNotificationPreference(
      scopeKey: serializer.fromJson<String>(json['scopeKey']),
      householdId: serializer.fromJson<String>(json['householdId']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      version: serializer.fromJson<int>(json['version']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scopeKey': serializer.toJson<String>(scopeKey),
      'householdId': serializer.toJson<String>(householdId),
      'enabled': serializer.toJson<bool>(enabled),
      'version': serializer.toJson<int>(version),
    };
  }

  LocalNotificationPreference copyWith({
    String? scopeKey,
    String? householdId,
    bool? enabled,
    int? version,
  }) => LocalNotificationPreference(
    scopeKey: scopeKey ?? this.scopeKey,
    householdId: householdId ?? this.householdId,
    enabled: enabled ?? this.enabled,
    version: version ?? this.version,
  );
  LocalNotificationPreference copyWithCompanion(
    LocalNotificationPreferencesCompanion data,
  ) {
    return LocalNotificationPreference(
      scopeKey: data.scopeKey.present ? data.scopeKey.value : this.scopeKey,
      householdId: data.householdId.present
          ? data.householdId.value
          : this.householdId,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      version: data.version.present ? data.version.value : this.version,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalNotificationPreference(')
          ..write('scopeKey: $scopeKey, ')
          ..write('householdId: $householdId, ')
          ..write('enabled: $enabled, ')
          ..write('version: $version')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(scopeKey, householdId, enabled, version);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalNotificationPreference &&
          other.scopeKey == this.scopeKey &&
          other.householdId == this.householdId &&
          other.enabled == this.enabled &&
          other.version == this.version);
}

class LocalNotificationPreferencesCompanion
    extends UpdateCompanion<LocalNotificationPreference> {
  final Value<String> scopeKey;
  final Value<String> householdId;
  final Value<bool> enabled;
  final Value<int> version;
  final Value<int> rowid;
  const LocalNotificationPreferencesCompanion({
    this.scopeKey = const Value.absent(),
    this.householdId = const Value.absent(),
    this.enabled = const Value.absent(),
    this.version = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalNotificationPreferencesCompanion.insert({
    required String scopeKey,
    required String householdId,
    required bool enabled,
    required int version,
    this.rowid = const Value.absent(),
  }) : scopeKey = Value(scopeKey),
       householdId = Value(householdId),
       enabled = Value(enabled),
       version = Value(version);
  static Insertable<LocalNotificationPreference> custom({
    Expression<String>? scopeKey,
    Expression<String>? householdId,
    Expression<bool>? enabled,
    Expression<int>? version,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scopeKey != null) 'scope_key': scopeKey,
      if (householdId != null) 'household_id': householdId,
      if (enabled != null) 'enabled': enabled,
      if (version != null) 'version': version,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalNotificationPreferencesCompanion copyWith({
    Value<String>? scopeKey,
    Value<String>? householdId,
    Value<bool>? enabled,
    Value<int>? version,
    Value<int>? rowid,
  }) {
    return LocalNotificationPreferencesCompanion(
      scopeKey: scopeKey ?? this.scopeKey,
      householdId: householdId ?? this.householdId,
      enabled: enabled ?? this.enabled,
      version: version ?? this.version,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scopeKey.present) {
      map['scope_key'] = Variable<String>(scopeKey.value);
    }
    if (householdId.present) {
      map['household_id'] = Variable<String>(householdId.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalNotificationPreferencesCompanion(')
          ..write('scopeKey: $scopeKey, ')
          ..write('householdId: $householdId, ')
          ..write('enabled: $enabled, ')
          ..write('version: $version, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $LocalHouseholdsTable localHouseholds = $LocalHouseholdsTable(
    this,
  );
  late final $LocalPetsTable localPets = $LocalPetsTable(this);
  late final $LocalTasksTable localTasks = $LocalTasksTable(this);
  late final $LocalRecordsTable localRecords = $LocalRecordsTable(this);
  late final $LocalMutationsTable localMutations = $LocalMutationsTable(this);
  late final $SyncCursorsTable syncCursors = $SyncCursorsTable(this);
  late final $LocalNotificationPreferencesTable localNotificationPreferences =
      $LocalNotificationPreferencesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localHouseholds,
    localPets,
    localTasks,
    localRecords,
    localMutations,
    syncCursors,
    localNotificationPreferences,
  ];
}

typedef $$LocalHouseholdsTableCreateCompanionBuilder =
    LocalHouseholdsCompanion Function({
      required String id,
      required String name,
      required String role,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalHouseholdsTableUpdateCompanionBuilder =
    LocalHouseholdsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> role,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalHouseholdsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalHouseholdsTable> {
  $$LocalHouseholdsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalHouseholdsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalHouseholdsTable> {
  $$LocalHouseholdsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalHouseholdsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalHouseholdsTable> {
  $$LocalHouseholdsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalHouseholdsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalHouseholdsTable,
          LocalHousehold,
          $$LocalHouseholdsTableFilterComposer,
          $$LocalHouseholdsTableOrderingComposer,
          $$LocalHouseholdsTableAnnotationComposer,
          $$LocalHouseholdsTableCreateCompanionBuilder,
          $$LocalHouseholdsTableUpdateCompanionBuilder,
          (
            LocalHousehold,
            BaseReferences<
              _$AppDatabase,
              $LocalHouseholdsTable,
              LocalHousehold
            >,
          ),
          LocalHousehold,
          PrefetchHooks Function()
        > {
  $$LocalHouseholdsTableTableManager(
    _$AppDatabase db,
    $LocalHouseholdsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalHouseholdsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalHouseholdsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalHouseholdsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalHouseholdsCompanion(
                id: id,
                name: name,
                role: role,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String role,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalHouseholdsCompanion.insert(
                id: id,
                name: name,
                role: role,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalHouseholdsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalHouseholdsTable,
      LocalHousehold,
      $$LocalHouseholdsTableFilterComposer,
      $$LocalHouseholdsTableOrderingComposer,
      $$LocalHouseholdsTableAnnotationComposer,
      $$LocalHouseholdsTableCreateCompanionBuilder,
      $$LocalHouseholdsTableUpdateCompanionBuilder,
      (
        LocalHousehold,
        BaseReferences<_$AppDatabase, $LocalHouseholdsTable, LocalHousehold>,
      ),
      LocalHousehold,
      PrefetchHooks Function()
    >;
typedef $$LocalPetsTableCreateCompanionBuilder =
    LocalPetsCompanion Function({
      required String id,
      required String householdId,
      required String name,
      required String species,
      Value<String?> avatarUrl,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LocalPetsTableUpdateCompanionBuilder =
    LocalPetsCompanion Function({
      Value<String> id,
      Value<String> householdId,
      Value<String> name,
      Value<String> species,
      Value<String?> avatarUrl,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalPetsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalPetsTable> {
  $$LocalPetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get species => $composableBuilder(
    column: $table.species,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get avatarUrl => $composableBuilder(
    column: $table.avatarUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalPetsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalPetsTable> {
  $$LocalPetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get species => $composableBuilder(
    column: $table.species,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get avatarUrl => $composableBuilder(
    column: $table.avatarUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalPetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalPetsTable> {
  $$LocalPetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get species =>
      $composableBuilder(column: $table.species, builder: (column) => column);

  GeneratedColumn<String> get avatarUrl =>
      $composableBuilder(column: $table.avatarUrl, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalPetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalPetsTable,
          LocalPet,
          $$LocalPetsTableFilterComposer,
          $$LocalPetsTableOrderingComposer,
          $$LocalPetsTableAnnotationComposer,
          $$LocalPetsTableCreateCompanionBuilder,
          $$LocalPetsTableUpdateCompanionBuilder,
          (LocalPet, BaseReferences<_$AppDatabase, $LocalPetsTable, LocalPet>),
          LocalPet,
          PrefetchHooks Function()
        > {
  $$LocalPetsTableTableManager(_$AppDatabase db, $LocalPetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalPetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalPetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalPetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> householdId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> species = const Value.absent(),
                Value<String?> avatarUrl = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPetsCompanion(
                id: id,
                householdId: householdId,
                name: name,
                species: species,
                avatarUrl: avatarUrl,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String householdId,
                required String name,
                required String species,
                Value<String?> avatarUrl = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalPetsCompanion.insert(
                id: id,
                householdId: householdId,
                name: name,
                species: species,
                avatarUrl: avatarUrl,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalPetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalPetsTable,
      LocalPet,
      $$LocalPetsTableFilterComposer,
      $$LocalPetsTableOrderingComposer,
      $$LocalPetsTableAnnotationComposer,
      $$LocalPetsTableCreateCompanionBuilder,
      $$LocalPetsTableUpdateCompanionBuilder,
      (LocalPet, BaseReferences<_$AppDatabase, $LocalPetsTable, LocalPet>),
      LocalPet,
      PrefetchHooks Function()
    >;
typedef $$LocalTasksTableCreateCompanionBuilder =
    LocalTasksCompanion Function({
      required String id,
      required String householdId,
      required String petId,
      required String petName,
      required String name,
      required String taskType,
      required String riskLevel,
      Value<String?> medicationSnapshotJson,
      required String status,
      required String displayStatus,
      required int version,
      required DateTime scheduledStartAt,
      required DateTime scheduledEndAt,
      Value<String?> latestRecordId,
      Value<String?> latestRecordType,
      Value<String?> actorName,
      Value<DateTime?> performedAt,
      Value<String?> primaryRecordId,
      Value<String?> primaryRecordType,
      Value<String?> primaryActorName,
      Value<DateTime?> primaryPerformedAt,
      Value<bool> pendingSync,
      required DateTime cachedAt,
      Value<int> rowid,
    });
typedef $$LocalTasksTableUpdateCompanionBuilder =
    LocalTasksCompanion Function({
      Value<String> id,
      Value<String> householdId,
      Value<String> petId,
      Value<String> petName,
      Value<String> name,
      Value<String> taskType,
      Value<String> riskLevel,
      Value<String?> medicationSnapshotJson,
      Value<String> status,
      Value<String> displayStatus,
      Value<int> version,
      Value<DateTime> scheduledStartAt,
      Value<DateTime> scheduledEndAt,
      Value<String?> latestRecordId,
      Value<String?> latestRecordType,
      Value<String?> actorName,
      Value<DateTime?> performedAt,
      Value<String?> primaryRecordId,
      Value<String?> primaryRecordType,
      Value<String?> primaryActorName,
      Value<DateTime?> primaryPerformedAt,
      Value<bool> pendingSync,
      Value<DateTime> cachedAt,
      Value<int> rowid,
    });

class $$LocalTasksTableFilterComposer
    extends Composer<_$AppDatabase, $LocalTasksTable> {
  $$LocalTasksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get petId => $composableBuilder(
    column: $table.petId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get petName => $composableBuilder(
    column: $table.petName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskType => $composableBuilder(
    column: $table.taskType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get riskLevel => $composableBuilder(
    column: $table.riskLevel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get medicationSnapshotJson => $composableBuilder(
    column: $table.medicationSnapshotJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayStatus => $composableBuilder(
    column: $table.displayStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get scheduledStartAt => $composableBuilder(
    column: $table.scheduledStartAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get scheduledEndAt => $composableBuilder(
    column: $table.scheduledEndAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get latestRecordId => $composableBuilder(
    column: $table.latestRecordId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get latestRecordType => $composableBuilder(
    column: $table.latestRecordType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actorName => $composableBuilder(
    column: $table.actorName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get performedAt => $composableBuilder(
    column: $table.performedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get primaryRecordId => $composableBuilder(
    column: $table.primaryRecordId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get primaryRecordType => $composableBuilder(
    column: $table.primaryRecordType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get primaryActorName => $composableBuilder(
    column: $table.primaryActorName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get primaryPerformedAt => $composableBuilder(
    column: $table.primaryPerformedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get cachedAt => $composableBuilder(
    column: $table.cachedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalTasksTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalTasksTable> {
  $$LocalTasksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get petId => $composableBuilder(
    column: $table.petId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get petName => $composableBuilder(
    column: $table.petName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskType => $composableBuilder(
    column: $table.taskType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get riskLevel => $composableBuilder(
    column: $table.riskLevel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get medicationSnapshotJson => $composableBuilder(
    column: $table.medicationSnapshotJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayStatus => $composableBuilder(
    column: $table.displayStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get scheduledStartAt => $composableBuilder(
    column: $table.scheduledStartAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get scheduledEndAt => $composableBuilder(
    column: $table.scheduledEndAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get latestRecordId => $composableBuilder(
    column: $table.latestRecordId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get latestRecordType => $composableBuilder(
    column: $table.latestRecordType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actorName => $composableBuilder(
    column: $table.actorName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get performedAt => $composableBuilder(
    column: $table.performedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get primaryRecordId => $composableBuilder(
    column: $table.primaryRecordId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get primaryRecordType => $composableBuilder(
    column: $table.primaryRecordType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get primaryActorName => $composableBuilder(
    column: $table.primaryActorName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get primaryPerformedAt => $composableBuilder(
    column: $table.primaryPerformedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get cachedAt => $composableBuilder(
    column: $table.cachedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalTasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalTasksTable> {
  $$LocalTasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get petId =>
      $composableBuilder(column: $table.petId, builder: (column) => column);

  GeneratedColumn<String> get petName =>
      $composableBuilder(column: $table.petName, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get taskType =>
      $composableBuilder(column: $table.taskType, builder: (column) => column);

  GeneratedColumn<String> get riskLevel =>
      $composableBuilder(column: $table.riskLevel, builder: (column) => column);

  GeneratedColumn<String> get medicationSnapshotJson => $composableBuilder(
    column: $table.medicationSnapshotJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get displayStatus => $composableBuilder(
    column: $table.displayStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<DateTime> get scheduledStartAt => $composableBuilder(
    column: $table.scheduledStartAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get scheduledEndAt => $composableBuilder(
    column: $table.scheduledEndAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get latestRecordId => $composableBuilder(
    column: $table.latestRecordId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get latestRecordType => $composableBuilder(
    column: $table.latestRecordType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get actorName =>
      $composableBuilder(column: $table.actorName, builder: (column) => column);

  GeneratedColumn<DateTime> get performedAt => $composableBuilder(
    column: $table.performedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get primaryRecordId => $composableBuilder(
    column: $table.primaryRecordId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get primaryRecordType => $composableBuilder(
    column: $table.primaryRecordType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get primaryActorName => $composableBuilder(
    column: $table.primaryActorName,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get primaryPerformedAt => $composableBuilder(
    column: $table.primaryPerformedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get pendingSync => $composableBuilder(
    column: $table.pendingSync,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get cachedAt =>
      $composableBuilder(column: $table.cachedAt, builder: (column) => column);
}

class $$LocalTasksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalTasksTable,
          LocalTask,
          $$LocalTasksTableFilterComposer,
          $$LocalTasksTableOrderingComposer,
          $$LocalTasksTableAnnotationComposer,
          $$LocalTasksTableCreateCompanionBuilder,
          $$LocalTasksTableUpdateCompanionBuilder,
          (
            LocalTask,
            BaseReferences<_$AppDatabase, $LocalTasksTable, LocalTask>,
          ),
          LocalTask,
          PrefetchHooks Function()
        > {
  $$LocalTasksTableTableManager(_$AppDatabase db, $LocalTasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalTasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalTasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalTasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> householdId = const Value.absent(),
                Value<String> petId = const Value.absent(),
                Value<String> petName = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> taskType = const Value.absent(),
                Value<String> riskLevel = const Value.absent(),
                Value<String?> medicationSnapshotJson = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> displayStatus = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<DateTime> scheduledStartAt = const Value.absent(),
                Value<DateTime> scheduledEndAt = const Value.absent(),
                Value<String?> latestRecordId = const Value.absent(),
                Value<String?> latestRecordType = const Value.absent(),
                Value<String?> actorName = const Value.absent(),
                Value<DateTime?> performedAt = const Value.absent(),
                Value<String?> primaryRecordId = const Value.absent(),
                Value<String?> primaryRecordType = const Value.absent(),
                Value<String?> primaryActorName = const Value.absent(),
                Value<DateTime?> primaryPerformedAt = const Value.absent(),
                Value<bool> pendingSync = const Value.absent(),
                Value<DateTime> cachedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTasksCompanion(
                id: id,
                householdId: householdId,
                petId: petId,
                petName: petName,
                name: name,
                taskType: taskType,
                riskLevel: riskLevel,
                medicationSnapshotJson: medicationSnapshotJson,
                status: status,
                displayStatus: displayStatus,
                version: version,
                scheduledStartAt: scheduledStartAt,
                scheduledEndAt: scheduledEndAt,
                latestRecordId: latestRecordId,
                latestRecordType: latestRecordType,
                actorName: actorName,
                performedAt: performedAt,
                primaryRecordId: primaryRecordId,
                primaryRecordType: primaryRecordType,
                primaryActorName: primaryActorName,
                primaryPerformedAt: primaryPerformedAt,
                pendingSync: pendingSync,
                cachedAt: cachedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String householdId,
                required String petId,
                required String petName,
                required String name,
                required String taskType,
                required String riskLevel,
                Value<String?> medicationSnapshotJson = const Value.absent(),
                required String status,
                required String displayStatus,
                required int version,
                required DateTime scheduledStartAt,
                required DateTime scheduledEndAt,
                Value<String?> latestRecordId = const Value.absent(),
                Value<String?> latestRecordType = const Value.absent(),
                Value<String?> actorName = const Value.absent(),
                Value<DateTime?> performedAt = const Value.absent(),
                Value<String?> primaryRecordId = const Value.absent(),
                Value<String?> primaryRecordType = const Value.absent(),
                Value<String?> primaryActorName = const Value.absent(),
                Value<DateTime?> primaryPerformedAt = const Value.absent(),
                Value<bool> pendingSync = const Value.absent(),
                required DateTime cachedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalTasksCompanion.insert(
                id: id,
                householdId: householdId,
                petId: petId,
                petName: petName,
                name: name,
                taskType: taskType,
                riskLevel: riskLevel,
                medicationSnapshotJson: medicationSnapshotJson,
                status: status,
                displayStatus: displayStatus,
                version: version,
                scheduledStartAt: scheduledStartAt,
                scheduledEndAt: scheduledEndAt,
                latestRecordId: latestRecordId,
                latestRecordType: latestRecordType,
                actorName: actorName,
                performedAt: performedAt,
                primaryRecordId: primaryRecordId,
                primaryRecordType: primaryRecordType,
                primaryActorName: primaryActorName,
                primaryPerformedAt: primaryPerformedAt,
                pendingSync: pendingSync,
                cachedAt: cachedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalTasksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalTasksTable,
      LocalTask,
      $$LocalTasksTableFilterComposer,
      $$LocalTasksTableOrderingComposer,
      $$LocalTasksTableAnnotationComposer,
      $$LocalTasksTableCreateCompanionBuilder,
      $$LocalTasksTableUpdateCompanionBuilder,
      (LocalTask, BaseReferences<_$AppDatabase, $LocalTasksTable, LocalTask>),
      LocalTask,
      PrefetchHooks Function()
    >;
typedef $$LocalRecordsTableCreateCompanionBuilder =
    LocalRecordsCompanion Function({
      required String id,
      required String householdId,
      required String taskId,
      required String type,
      Value<String?> actorName,
      required DateTime performedAt,
      required DateTime cachedAt,
      Value<int> rowid,
    });
typedef $$LocalRecordsTableUpdateCompanionBuilder =
    LocalRecordsCompanion Function({
      Value<String> id,
      Value<String> householdId,
      Value<String> taskId,
      Value<String> type,
      Value<String?> actorName,
      Value<DateTime> performedAt,
      Value<DateTime> cachedAt,
      Value<int> rowid,
    });

class $$LocalRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalRecordsTable> {
  $$LocalRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actorName => $composableBuilder(
    column: $table.actorName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get performedAt => $composableBuilder(
    column: $table.performedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get cachedAt => $composableBuilder(
    column: $table.cachedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalRecordsTable> {
  $$LocalRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get taskId => $composableBuilder(
    column: $table.taskId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actorName => $composableBuilder(
    column: $table.actorName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get performedAt => $composableBuilder(
    column: $table.performedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get cachedAt => $composableBuilder(
    column: $table.cachedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalRecordsTable> {
  $$LocalRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get actorName =>
      $composableBuilder(column: $table.actorName, builder: (column) => column);

  GeneratedColumn<DateTime> get performedAt => $composableBuilder(
    column: $table.performedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get cachedAt =>
      $composableBuilder(column: $table.cachedAt, builder: (column) => column);
}

class $$LocalRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalRecordsTable,
          LocalRecord,
          $$LocalRecordsTableFilterComposer,
          $$LocalRecordsTableOrderingComposer,
          $$LocalRecordsTableAnnotationComposer,
          $$LocalRecordsTableCreateCompanionBuilder,
          $$LocalRecordsTableUpdateCompanionBuilder,
          (
            LocalRecord,
            BaseReferences<_$AppDatabase, $LocalRecordsTable, LocalRecord>,
          ),
          LocalRecord,
          PrefetchHooks Function()
        > {
  $$LocalRecordsTableTableManager(_$AppDatabase db, $LocalRecordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> householdId = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String?> actorName = const Value.absent(),
                Value<DateTime> performedAt = const Value.absent(),
                Value<DateTime> cachedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalRecordsCompanion(
                id: id,
                householdId: householdId,
                taskId: taskId,
                type: type,
                actorName: actorName,
                performedAt: performedAt,
                cachedAt: cachedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String householdId,
                required String taskId,
                required String type,
                Value<String?> actorName = const Value.absent(),
                required DateTime performedAt,
                required DateTime cachedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalRecordsCompanion.insert(
                id: id,
                householdId: householdId,
                taskId: taskId,
                type: type,
                actorName: actorName,
                performedAt: performedAt,
                cachedAt: cachedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalRecordsTable,
      LocalRecord,
      $$LocalRecordsTableFilterComposer,
      $$LocalRecordsTableOrderingComposer,
      $$LocalRecordsTableAnnotationComposer,
      $$LocalRecordsTableCreateCompanionBuilder,
      $$LocalRecordsTableUpdateCompanionBuilder,
      (
        LocalRecord,
        BaseReferences<_$AppDatabase, $LocalRecordsTable, LocalRecord>,
      ),
      LocalRecord,
      PrefetchHooks Function()
    >;
typedef $$LocalMutationsTableCreateCompanionBuilder =
    LocalMutationsCompanion Function({
      required String requestId,
      required String householdId,
      required String resourceId,
      required String kind,
      required String payloadJson,
      Value<String> state,
      Value<int> attempts,
      Value<String?> lastErrorCode,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$LocalMutationsTableUpdateCompanionBuilder =
    LocalMutationsCompanion Function({
      Value<String> requestId,
      Value<String> householdId,
      Value<String> resourceId,
      Value<String> kind,
      Value<String> payloadJson,
      Value<String> state,
      Value<int> attempts,
      Value<String?> lastErrorCode,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$LocalMutationsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalMutationsTable> {
  $$LocalMutationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get requestId => $composableBuilder(
    column: $table.requestId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resourceId => $composableBuilder(
    column: $table.resourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalMutationsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalMutationsTable> {
  $$LocalMutationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get requestId => $composableBuilder(
    column: $table.requestId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resourceId => $composableBuilder(
    column: $table.resourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalMutationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalMutationsTable> {
  $$LocalMutationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get requestId =>
      $composableBuilder(column: $table.requestId, builder: (column) => column);

  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get resourceId => $composableBuilder(
    column: $table.resourceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<String> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$LocalMutationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalMutationsTable,
          LocalMutation,
          $$LocalMutationsTableFilterComposer,
          $$LocalMutationsTableOrderingComposer,
          $$LocalMutationsTableAnnotationComposer,
          $$LocalMutationsTableCreateCompanionBuilder,
          $$LocalMutationsTableUpdateCompanionBuilder,
          (
            LocalMutation,
            BaseReferences<_$AppDatabase, $LocalMutationsTable, LocalMutation>,
          ),
          LocalMutation,
          PrefetchHooks Function()
        > {
  $$LocalMutationsTableTableManager(
    _$AppDatabase db,
    $LocalMutationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalMutationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalMutationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalMutationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> requestId = const Value.absent(),
                Value<String> householdId = const Value.absent(),
                Value<String> resourceId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<String?> lastErrorCode = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalMutationsCompanion(
                requestId: requestId,
                householdId: householdId,
                resourceId: resourceId,
                kind: kind,
                payloadJson: payloadJson,
                state: state,
                attempts: attempts,
                lastErrorCode: lastErrorCode,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String requestId,
                required String householdId,
                required String resourceId,
                required String kind,
                required String payloadJson,
                Value<String> state = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<String?> lastErrorCode = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalMutationsCompanion.insert(
                requestId: requestId,
                householdId: householdId,
                resourceId: resourceId,
                kind: kind,
                payloadJson: payloadJson,
                state: state,
                attempts: attempts,
                lastErrorCode: lastErrorCode,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalMutationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalMutationsTable,
      LocalMutation,
      $$LocalMutationsTableFilterComposer,
      $$LocalMutationsTableOrderingComposer,
      $$LocalMutationsTableAnnotationComposer,
      $$LocalMutationsTableCreateCompanionBuilder,
      $$LocalMutationsTableUpdateCompanionBuilder,
      (
        LocalMutation,
        BaseReferences<_$AppDatabase, $LocalMutationsTable, LocalMutation>,
      ),
      LocalMutation,
      PrefetchHooks Function()
    >;
typedef $$SyncCursorsTableCreateCompanionBuilder =
    SyncCursorsCompanion Function({
      required String householdId,
      required String cursor,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$SyncCursorsTableUpdateCompanionBuilder =
    SyncCursorsCompanion Function({
      Value<String> householdId,
      Value<String> cursor,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$SyncCursorsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncCursorsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncCursorsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncCursorsTable> {
  $$SyncCursorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cursor =>
      $composableBuilder(column: $table.cursor, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SyncCursorsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncCursorsTable,
          SyncCursor,
          $$SyncCursorsTableFilterComposer,
          $$SyncCursorsTableOrderingComposer,
          $$SyncCursorsTableAnnotationComposer,
          $$SyncCursorsTableCreateCompanionBuilder,
          $$SyncCursorsTableUpdateCompanionBuilder,
          (
            SyncCursor,
            BaseReferences<_$AppDatabase, $SyncCursorsTable, SyncCursor>,
          ),
          SyncCursor,
          PrefetchHooks Function()
        > {
  $$SyncCursorsTableTableManager(_$AppDatabase db, $SyncCursorsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncCursorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncCursorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncCursorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> householdId = const Value.absent(),
                Value<String> cursor = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion(
                householdId: householdId,
                cursor: cursor,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String householdId,
                required String cursor,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncCursorsCompanion.insert(
                householdId: householdId,
                cursor: cursor,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncCursorsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncCursorsTable,
      SyncCursor,
      $$SyncCursorsTableFilterComposer,
      $$SyncCursorsTableOrderingComposer,
      $$SyncCursorsTableAnnotationComposer,
      $$SyncCursorsTableCreateCompanionBuilder,
      $$SyncCursorsTableUpdateCompanionBuilder,
      (
        SyncCursor,
        BaseReferences<_$AppDatabase, $SyncCursorsTable, SyncCursor>,
      ),
      SyncCursor,
      PrefetchHooks Function()
    >;
typedef $$LocalNotificationPreferencesTableCreateCompanionBuilder =
    LocalNotificationPreferencesCompanion Function({
      required String scopeKey,
      required String householdId,
      required bool enabled,
      required int version,
      Value<int> rowid,
    });
typedef $$LocalNotificationPreferencesTableUpdateCompanionBuilder =
    LocalNotificationPreferencesCompanion Function({
      Value<String> scopeKey,
      Value<String> householdId,
      Value<bool> enabled,
      Value<int> version,
      Value<int> rowid,
    });

class $$LocalNotificationPreferencesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalNotificationPreferencesTable> {
  $$LocalNotificationPreferencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalNotificationPreferencesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalNotificationPreferencesTable> {
  $$LocalNotificationPreferencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalNotificationPreferencesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalNotificationPreferencesTable> {
  $$LocalNotificationPreferencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get scopeKey =>
      $composableBuilder(column: $table.scopeKey, builder: (column) => column);

  GeneratedColumn<String> get householdId => $composableBuilder(
    column: $table.householdId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);
}

class $$LocalNotificationPreferencesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalNotificationPreferencesTable,
          LocalNotificationPreference,
          $$LocalNotificationPreferencesTableFilterComposer,
          $$LocalNotificationPreferencesTableOrderingComposer,
          $$LocalNotificationPreferencesTableAnnotationComposer,
          $$LocalNotificationPreferencesTableCreateCompanionBuilder,
          $$LocalNotificationPreferencesTableUpdateCompanionBuilder,
          (
            LocalNotificationPreference,
            BaseReferences<
              _$AppDatabase,
              $LocalNotificationPreferencesTable,
              LocalNotificationPreference
            >,
          ),
          LocalNotificationPreference,
          PrefetchHooks Function()
        > {
  $$LocalNotificationPreferencesTableTableManager(
    _$AppDatabase db,
    $LocalNotificationPreferencesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalNotificationPreferencesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$LocalNotificationPreferencesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalNotificationPreferencesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> scopeKey = const Value.absent(),
                Value<String> householdId = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalNotificationPreferencesCompanion(
                scopeKey: scopeKey,
                householdId: householdId,
                enabled: enabled,
                version: version,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String scopeKey,
                required String householdId,
                required bool enabled,
                required int version,
                Value<int> rowid = const Value.absent(),
              }) => LocalNotificationPreferencesCompanion.insert(
                scopeKey: scopeKey,
                householdId: householdId,
                enabled: enabled,
                version: version,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalNotificationPreferencesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalNotificationPreferencesTable,
      LocalNotificationPreference,
      $$LocalNotificationPreferencesTableFilterComposer,
      $$LocalNotificationPreferencesTableOrderingComposer,
      $$LocalNotificationPreferencesTableAnnotationComposer,
      $$LocalNotificationPreferencesTableCreateCompanionBuilder,
      $$LocalNotificationPreferencesTableUpdateCompanionBuilder,
      (
        LocalNotificationPreference,
        BaseReferences<
          _$AppDatabase,
          $LocalNotificationPreferencesTable,
          LocalNotificationPreference
        >,
      ),
      LocalNotificationPreference,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$LocalHouseholdsTableTableManager get localHouseholds =>
      $$LocalHouseholdsTableTableManager(_db, _db.localHouseholds);
  $$LocalPetsTableTableManager get localPets =>
      $$LocalPetsTableTableManager(_db, _db.localPets);
  $$LocalTasksTableTableManager get localTasks =>
      $$LocalTasksTableTableManager(_db, _db.localTasks);
  $$LocalRecordsTableTableManager get localRecords =>
      $$LocalRecordsTableTableManager(_db, _db.localRecords);
  $$LocalMutationsTableTableManager get localMutations =>
      $$LocalMutationsTableTableManager(_db, _db.localMutations);
  $$SyncCursorsTableTableManager get syncCursors =>
      $$SyncCursorsTableTableManager(_db, _db.syncCursors);
  $$LocalNotificationPreferencesTableTableManager
  get localNotificationPreferences =>
      $$LocalNotificationPreferencesTableTableManager(
        _db,
        _db.localNotificationPreferences,
      );
}
