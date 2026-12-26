// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'today_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PersonSummary _$PersonSummaryFromJson(Map<String, dynamic> json) =>
    PersonSummary(
      id: json['id'] as String,
      nickname: json['nickname'] as String,
    );

Map<String, dynamic> _$PersonSummaryToJson(PersonSummary instance) =>
    <String, dynamic>{'id': instance.id, 'nickname': instance.nickname};

PetSummary _$PetSummaryFromJson(Map<String, dynamic> json) => PetSummary(
  id: json['id'] as String,
  name: json['name'] as String,
  species: json['species'] as String,
  avatarUrl: json['avatarUrl'] as String?,
);

Map<String, dynamic> _$PetSummaryToJson(PetSummary instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'species': instance.species,
      'avatarUrl': instance.avatarUrl,
    };

TaskPetSummary _$TaskPetSummaryFromJson(Map<String, dynamic> json) =>
    TaskPetSummary(
      id: json['id'] as String,
      name: json['name'] as String,
      avatarUrl: json['avatarUrl'] as String?,
    );

Map<String, dynamic> _$TaskPetSummaryToJson(TaskPetSummary instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'avatarUrl': instance.avatarUrl,
    };

LatestRecordSummary _$LatestRecordSummaryFromJson(Map<String, dynamic> json) =>
    LatestRecordSummary(
      id: json['id'] as String,
      type: json['type'] as String,
      performedAt: DateTime.parse(json['performedAt'] as String),
      actor: PersonSummary.fromJson(json['actor'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$LatestRecordSummaryToJson(
  LatestRecordSummary instance,
) => <String, dynamic>{
  'id': instance.id,
  'type': instance.type,
  'performedAt': instance.performedAt.toIso8601String(),
  'actor': instance.actor,
};

MedicationSnapshot _$MedicationSnapshotFromJson(Map<String, dynamic> json) =>
    MedicationSnapshot(
      medicationName: json['medicationName'] as String,
      doseValue: json['doseValue'] as String,
      doseUnit: json['doseUnit'] as String,
      administrationRoute: json['administrationRoute'] as String,
    );

Map<String, dynamic> _$MedicationSnapshotToJson(MedicationSnapshot instance) =>
    <String, dynamic>{
      'medicationName': instance.medicationName,
      'doseValue': instance.doseValue,
      'doseUnit': instance.doseUnit,
      'administrationRoute': instance.administrationRoute,
    };

TodayTask _$TodayTaskFromJson(Map<String, dynamic> json) => TodayTask(
  id: json['id'] as String,
  version: (json['version'] as num).toInt(),
  name: json['name'] as String,
  taskType: json['taskType'] as String,
  riskLevel: json['riskLevel'] as String,
  medicationSnapshot: json['medicationSnapshot'] == null
      ? null
      : MedicationSnapshot.fromJson(
          json['medicationSnapshot'] as Map<String, dynamic>,
        ),
  status: json['status'] as String,
  displayStatus: json['displayStatus'] as String,
  scheduledStartAt: DateTime.parse(json['scheduledStartAt'] as String),
  scheduledEndAt: DateTime.parse(json['scheduledEndAt'] as String),
  pet: TaskPetSummary.fromJson(json['pet'] as Map<String, dynamic>),
  assignmentMode: json['assignmentMode'] as String? ?? 'EVERYONE',
  assigneeCount: (json['assigneeCount'] as num?)?.toInt() ?? 0,
  assignee: json['assignee'] == null
      ? null
      : PersonSummary.fromJson(json['assignee'] as Map<String, dynamic>),
  latestRecord: json['latestRecord'] == null
      ? null
      : LatestRecordSummary.fromJson(
          json['latestRecord'] as Map<String, dynamic>,
        ),
  primaryRecord: json['primaryRecord'] == null
      ? null
      : LatestRecordSummary.fromJson(
          json['primaryRecord'] as Map<String, dynamic>,
        ),
);

Map<String, dynamic> _$TodayTaskToJson(TodayTask instance) => <String, dynamic>{
  'id': instance.id,
  'version': instance.version,
  'name': instance.name,
  'taskType': instance.taskType,
  'riskLevel': instance.riskLevel,
  'medicationSnapshot': instance.medicationSnapshot,
  'status': instance.status,
  'displayStatus': instance.displayStatus,
  'scheduledStartAt': instance.scheduledStartAt.toIso8601String(),
  'scheduledEndAt': instance.scheduledEndAt.toIso8601String(),
  'pet': instance.pet,
  'assignmentMode': instance.assignmentMode,
  'assigneeCount': instance.assigneeCount,
  'assignee': instance.assignee,
  'latestRecord': instance.latestRecord,
  'primaryRecord': instance.primaryRecord,
};

TodayProgress _$TodayProgressFromJson(Map<String, dynamic> json) =>
    TodayProgress(
      completed: (json['completed'] as num).toInt(),
      total: (json['total'] as num).toInt(),
      ratio: (json['ratio'] as num).toDouble(),
    );

Map<String, dynamic> _$TodayProgressToJson(TodayProgress instance) =>
    <String, dynamic>{
      'completed': instance.completed,
      'total': instance.total,
      'ratio': instance.ratio,
    };

RecentActivity _$RecentActivityFromJson(Map<String, dynamic> json) =>
    RecentActivity(
      id: json['id'] as String,
      action: json['action'] as String,
      resourceType: json['resourceType'] as String,
      resourceId: json['resourceId'] as String,
      occurredAt: DateTime.parse(json['occurredAt'] as String),
      actor: json['actor'] == null
          ? null
          : PersonSummary.fromJson(json['actor'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$RecentActivityToJson(RecentActivity instance) =>
    <String, dynamic>{
      'id': instance.id,
      'action': instance.action,
      'resourceType': instance.resourceType,
      'resourceId': instance.resourceId,
      'occurredAt': instance.occurredAt.toIso8601String(),
      'actor': instance.actor,
    };

TodayData _$TodayDataFromJson(Map<String, dynamic> json) => TodayData(
  householdId: json['householdId'] as String,
  canManageTasks: json['canManageTasks'] as bool? ?? false,
  date: json['date'] as String,
  timezone: json['timezone'] as String,
  generatedAt: DateTime.parse(json['generatedAt'] as String),
  pets: (json['pets'] as List<dynamic>)
      .map((e) => PetSummary.fromJson(e as Map<String, dynamic>))
      .toList(),
  progress: TodayProgress.fromJson(json['progress'] as Map<String, dynamic>),
  urgentTasks: (json['urgentTasks'] as List<dynamic>)
      .map((e) => TodayTask.fromJson(e as Map<String, dynamic>))
      .toList(),
  tasks: (json['tasks'] as List<dynamic>)
      .map((e) => TodayTask.fromJson(e as Map<String, dynamic>))
      .toList(),
  selectedPetId: json['selectedPetId'] as String?,
  recentActivity: json['recentActivity'] == null
      ? null
      : RecentActivity.fromJson(json['recentActivity'] as Map<String, dynamic>),
);

Map<String, dynamic> _$TodayDataToJson(TodayData instance) => <String, dynamic>{
  'householdId': instance.householdId,
  'canManageTasks': instance.canManageTasks,
  'date': instance.date,
  'timezone': instance.timezone,
  'generatedAt': instance.generatedAt.toIso8601String(),
  'pets': instance.pets,
  'selectedPetId': instance.selectedPetId,
  'progress': instance.progress,
  'urgentTasks': instance.urgentTasks,
  'tasks': instance.tasks,
  'recentActivity': instance.recentActivity,
};
