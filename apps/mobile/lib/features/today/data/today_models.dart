import 'package:json_annotation/json_annotation.dart';

part 'today_models.g.dart';

@JsonSerializable()
class PersonSummary {
  const PersonSummary({required this.id, required this.nickname});
  final String id;
  final String nickname;
  factory PersonSummary.fromJson(Map<String, dynamic> json) =>
      _$PersonSummaryFromJson(json);
  Map<String, dynamic> toJson() => _$PersonSummaryToJson(this);
}

@JsonSerializable()
class PetSummary {
  const PetSummary({
    required this.id,
    required this.name,
    required this.species,
    this.avatarUrl,
  });
  final String id;
  final String name;
  final String species;
  final String? avatarUrl;
  factory PetSummary.fromJson(Map<String, dynamic> json) =>
      _$PetSummaryFromJson(json);
  Map<String, dynamic> toJson() => _$PetSummaryToJson(this);
}

@JsonSerializable()
class TaskPetSummary {
  const TaskPetSummary({required this.id, required this.name, this.avatarUrl});
  final String id;
  final String name;
  final String? avatarUrl;
  factory TaskPetSummary.fromJson(Map<String, dynamic> json) =>
      _$TaskPetSummaryFromJson(json);
  Map<String, dynamic> toJson() => _$TaskPetSummaryToJson(this);
}

@JsonSerializable()
class LatestRecordSummary {
  const LatestRecordSummary({
    required this.id,
    required this.type,
    required this.performedAt,
    required this.actor,
  });
  final String id;
  final String type;
  final DateTime performedAt;
  final PersonSummary actor;
  factory LatestRecordSummary.fromJson(Map<String, dynamic> json) =>
      _$LatestRecordSummaryFromJson(json);
  Map<String, dynamic> toJson() => _$LatestRecordSummaryToJson(this);
}

@JsonSerializable()
class MedicationSnapshot {
  const MedicationSnapshot({
    required this.medicationName,
    required this.doseValue,
    required this.doseUnit,
    required this.administrationRoute,
  });
  final String medicationName;
  final String doseValue;
  final String doseUnit;
  final String administrationRoute;
  factory MedicationSnapshot.fromJson(Map<String, dynamic> json) =>
      _$MedicationSnapshotFromJson(json);
  Map<String, dynamic> toJson() => _$MedicationSnapshotToJson(this);
}

@JsonSerializable()
class TodayTask {
  const TodayTask({
    required this.id,
    required this.version,
    required this.name,
    required this.taskType,
    required this.riskLevel,
    this.medicationSnapshot,
    required this.status,
    required this.displayStatus,
    required this.scheduledStartAt,
    required this.scheduledEndAt,
    required this.pet,
    this.assignmentMode = 'EVERYONE',
    this.assigneeCount = 0,
    this.assignee,
    this.latestRecord,
    this.primaryRecord,
    this.pendingSync = false,
  });
  final String id;
  final int version;
  final String name;
  final String taskType;
  final String riskLevel;
  final MedicationSnapshot? medicationSnapshot;
  final String status;
  final String displayStatus;
  final DateTime scheduledStartAt;
  final DateTime scheduledEndAt;
  final TaskPetSummary pet;
  @JsonKey(defaultValue: 'EVERYONE')
  final String assignmentMode;
  @JsonKey(defaultValue: 0)
  final int assigneeCount;
  final PersonSummary? assignee;
  final LatestRecordSummary? latestRecord;
  final LatestRecordSummary? primaryRecord;
  @JsonKey(includeFromJson: false, includeToJson: false)
  final bool pendingSync;

  TodayTask copyWith({
    int? version,
    String? status,
    String? displayStatus,
    LatestRecordSummary? latestRecord,
    LatestRecordSummary? primaryRecord,
    bool? pendingSync,
    bool clearRecords = false,
  }) => TodayTask(
    id: id,
    version: version ?? this.version,
    name: name,
    taskType: taskType,
    riskLevel: riskLevel,
    medicationSnapshot: medicationSnapshot,
    status: status ?? this.status,
    displayStatus: displayStatus ?? this.displayStatus,
    scheduledStartAt: scheduledStartAt,
    scheduledEndAt: scheduledEndAt,
    pet: pet,
    assignmentMode: assignmentMode,
    assigneeCount: assigneeCount,
    assignee: assignee,
    latestRecord: clearRecords ? null : latestRecord ?? this.latestRecord,
    primaryRecord: clearRecords ? null : primaryRecord ?? this.primaryRecord,
    pendingSync: pendingSync ?? this.pendingSync,
  );

  factory TodayTask.fromJson(Map<String, dynamic> json) {
    final task = _$TodayTaskFromJson(json);
    final latestRecord = task.latestRecord;
    if (task.primaryRecord == null &&
        latestRecord != null &&
        const ['COMPLETION', 'CORRECTION'].contains(latestRecord.type)) {
      return task.copyWith(primaryRecord: latestRecord);
    }
    return task;
  }
  Map<String, dynamic> toJson() => _$TodayTaskToJson(this);
}

@JsonSerializable()
class TodayProgress {
  const TodayProgress({
    required this.completed,
    required this.total,
    required this.ratio,
  });
  final int completed;
  final int total;
  final double ratio;
  factory TodayProgress.fromJson(Map<String, dynamic> json) =>
      _$TodayProgressFromJson(json);
  Map<String, dynamic> toJson() => _$TodayProgressToJson(this);
}

class OfflineConflict {
  const OfflineConflict({
    required this.requestId,
    required this.taskId,
    required this.localPerformedAt,
    required this.code,
    this.taskLabel,
    this.serverRecord,
  });
  final String requestId;
  final String taskId;
  final DateTime localPerformedAt;
  final String code;
  final String? taskLabel;
  final ConflictRecord? serverRecord;
}

class ConflictRecord {
  const ConflictRecord(
    this.recordId,
    this.actorName,
    this.performedAt, {
    this.recordType = 'COMPLETION',
  });
  final String recordType;
  final String recordId;
  final String actorName;
  final DateTime performedAt;

  static ConflictRecord? parse(Object? details) {
    if (details case {
      'recordId': final String id,
      'actorName': final String actor,
      'performedAt': final String timestamp,
    }) {
      final time = DateTime.tryParse(timestamp);
      if (time != null) {
        return ConflictRecord(
          id,
          actor,
          time,
          recordType: details['recordType'] == 'CORRECTION'
              ? 'CORRECTION'
              : 'COMPLETION',
        );
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'recordId': recordId,
    'recordType': recordType,
    'actorName': actorName,
    'performedAt': performedAt.toUtc().toIso8601String(),
  };
}

@JsonSerializable()
class RecentActivity {
  const RecentActivity({
    required this.id,
    required this.action,
    required this.resourceType,
    required this.resourceId,
    required this.occurredAt,
    this.actor,
  });
  final String id;
  final String action;
  final String resourceType;
  final String resourceId;
  final DateTime occurredAt;
  final PersonSummary? actor;
  factory RecentActivity.fromJson(Map<String, dynamic> json) =>
      _$RecentActivityFromJson(json);
  Map<String, dynamic> toJson() => _$RecentActivityToJson(this);
}

@JsonSerializable()
class TodayData {
  const TodayData({
    required this.householdId,
    this.canManageTasks = false,
    this.fromCache = false,
    required this.date,
    required this.timezone,
    required this.generatedAt,
    required this.pets,
    required this.progress,
    required this.urgentTasks,
    required this.tasks,
    this.selectedPetId,
    this.offlineConflicts = const [],
    this.recentActivity,
  });
  final String householdId;
  final bool canManageTasks;
  @JsonKey(includeFromJson: false, includeToJson: false)
  final bool fromCache;
  final String date;
  final String timezone;
  final DateTime generatedAt;
  final List<PetSummary> pets;
  final String? selectedPetId;
  final TodayProgress progress;
  final List<TodayTask> urgentTasks;
  final List<TodayTask> tasks;
  final RecentActivity? recentActivity;
  @JsonKey(includeFromJson: false, includeToJson: false)
  final List<OfflineConflict> offlineConflicts;

  TodayData copyWith({
    String? selectedPetId,
    TodayProgress? progress,
    List<TodayTask>? urgentTasks,
    List<TodayTask>? tasks,
    List<OfflineConflict>? offlineConflicts,
  }) => TodayData(
    householdId: householdId,
    canManageTasks: canManageTasks,
    fromCache: fromCache,
    date: date,
    timezone: timezone,
    generatedAt: generatedAt,
    pets: pets,
    selectedPetId: selectedPetId ?? this.selectedPetId,
    progress: progress ?? this.progress,
    urgentTasks: urgentTasks ?? this.urgentTasks,
    tasks: tasks ?? this.tasks,
    recentActivity: recentActivity,
    offlineConflicts: offlineConflicts ?? this.offlineConflicts,
  );

  factory TodayData.fromJson(Map<String, dynamic> json) =>
      _$TodayDataFromJson(json);
  Map<String, dynamic> toJson() => _$TodayDataToJson(this);
}
