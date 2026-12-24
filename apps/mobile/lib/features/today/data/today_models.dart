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
class TodayTask {
  const TodayTask({
    required this.id,
    required this.version,
    required this.name,
    required this.taskType,
    required this.riskLevel,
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
  }) => TodayTask(
    id: id,
    version: version ?? this.version,
    name: name,
    taskType: taskType,
    riskLevel: riskLevel,
    status: status ?? this.status,
    displayStatus: displayStatus ?? this.displayStatus,
    scheduledStartAt: scheduledStartAt,
    scheduledEndAt: scheduledEndAt,
    pet: pet,
    assignmentMode: assignmentMode,
    assigneeCount: assigneeCount,
    assignee: assignee,
    latestRecord: latestRecord ?? this.latestRecord,
    primaryRecord: primaryRecord ?? this.primaryRecord,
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
  });
  final String requestId;
  final String taskId;
  final DateTime localPerformedAt;
  final String code;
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
