import 'package:json_annotation/json_annotation.dart';

import '../../today/data/today_models.dart';

part 'timeline_models.g.dart';

@JsonSerializable()
class TimelineItem {
  const TimelineItem({
    required this.id,
    required this.action,
    required this.resourceType,
    required this.resourceId,
    required this.occurredAt,
    this.resourceName,
    this.actor,
  });
  final String id;
  final String action;
  final String resourceType;
  final String resourceId;
  final String? resourceName;
  final DateTime occurredAt;
  final PersonSummary? actor;
  factory TimelineItem.fromJson(Map<String, dynamic> json) =>
      _$TimelineItemFromJson(json);
  Map<String, dynamic> toJson() => _$TimelineItemToJson(this);
}

@JsonSerializable()
class TimelinePage {
  const TimelinePage({
    required this.items,
    this.nextCursor,
    this.historyScope = 'LAST_30_DAYS',
  });
  final List<TimelineItem> items;
  final String? nextCursor;
  @JsonKey(defaultValue: 'LAST_30_DAYS')
  final String historyScope;
  factory TimelinePage.fromJson(Map<String, dynamic> json) =>
      _$TimelinePageFromJson(json);
  Map<String, dynamic> toJson() => _$TimelinePageToJson(this);
}
