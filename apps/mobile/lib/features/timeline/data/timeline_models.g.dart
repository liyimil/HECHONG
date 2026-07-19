// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'timeline_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TimelineItem _$TimelineItemFromJson(Map<String, dynamic> json) => TimelineItem(
  id: json['id'] as String,
  action: json['action'] as String,
  resourceType: json['resourceType'] as String,
  resourceId: json['resourceId'] as String,
  occurredAt: DateTime.parse(json['occurredAt'] as String),
  resourceName: json['resourceName'] as String?,
  actor: json['actor'] == null
      ? null
      : PersonSummary.fromJson(json['actor'] as Map<String, dynamic>),
);

Map<String, dynamic> _$TimelineItemToJson(TimelineItem instance) =>
    <String, dynamic>{
      'id': instance.id,
      'action': instance.action,
      'resourceType': instance.resourceType,
      'resourceId': instance.resourceId,
      'resourceName': instance.resourceName,
      'occurredAt': instance.occurredAt.toIso8601String(),
      'actor': instance.actor,
    };

TimelinePage _$TimelinePageFromJson(Map<String, dynamic> json) => TimelinePage(
  items: (json['items'] as List<dynamic>)
      .map((e) => TimelineItem.fromJson(e as Map<String, dynamic>))
      .toList(),
  nextCursor: json['nextCursor'] as String?,
  historyScope: json['historyScope'] as String? ?? 'LAST_30_DAYS',
);

Map<String, dynamic> _$TimelinePageToJson(TimelinePage instance) =>
    <String, dynamic>{
      'items': instance.items,
      'nextCursor': instance.nextCursor,
      'historyScope': instance.historyScope,
    };
