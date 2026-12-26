import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';

class ActiveInvitation {
  ActiveInvitation.fromJson(Map<String, dynamic> data)
    : id = data['id'] as String,
      creator = (data['createdBy'] as Map)['nickname'] as String? ?? '家庭成员',
      role = data['role'] as String,
      createdAt = DateTime.parse(data['createdAt'] as String),
      expiresAt = DateTime.parse(data['expiresAt'] as String),
      remaining = (data['maxUses'] as int) - (data['usedCount'] as int);

  final String id;
  final String creator;
  final String role;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int remaining;
}

class HouseholdSummary {
  const HouseholdSummary({
    required this.id,
    required this.name,
    required this.role,
  });
  final String id;
  final String name;
  final String role;
}

class HouseholdDetail {
  const HouseholdDetail({
    required this.id,
    required this.name,
    required this.role,
    required this.version,
  });
  final String id;
  final String name;
  final String role;
  final int version;
}

class HouseholdMember {
  const HouseholdMember({
    required this.userId,
    required this.nickname,
    required this.role,
    required this.version,
  });
  final String userId;
  final String nickname;
  final String role;
  final int version;
}

class PetDetail {
  const PetDetail({
    required this.id,
    required this.name,
    required this.species,
    required this.version,
    this.birthDate,
    this.weightGrams,
  });
  final String id;
  final String name;
  final String species;
  final int version;
  final DateTime? birthDate;
  final int? weightGrams;
}

class LoginDevice {
  const LoginDevice({
    required this.id,
    required this.platform,
    required this.current,
    required this.lastSeenAt,
    required this.revoked,
  });
  final String id;
  final String platform;
  final bool current;
  final DateTime lastSeenAt;
  final bool revoked;
}

class NotificationPreference {
  const NotificationPreference({
    required this.enabled,
    required this.version,
    this.petId,
    this.taskType,
  });
  final String? petId;
  final String? taskType;
  final bool enabled;
  final int version;
}

class CarePlanDetail {
  const CarePlanDetail({
    required this.id,
    required this.petId,
    required this.name,
    required this.taskType,
    required this.scheduleType,
    required this.localTime,
    required this.windowMinutes,
    required this.upcomingReminderMinutes,
    required this.overdueReminderMinutes,
    required this.escalationReminderMinutes,
    required this.paused,
    required this.version,
  });

  factory CarePlanDetail.fromJson(Map<String, dynamic> json) {
    final scheduleRule = json['scheduleRule']! as Map<String, dynamic>;
    final reminderRule = json['reminderRule']! as Map<String, dynamic>;
    return CarePlanDetail(
      id: json['id']! as String,
      petId: json['petId']! as String,
      name: json['name']! as String,
      taskType: json['taskType']! as String,
      scheduleType: scheduleRule['type']! as String,
      localTime: scheduleRule['localTime']! as String,
      windowMinutes: scheduleRule['windowMinutes']! as int,
      upcomingReminderMinutes: reminderRule['upcomingMinutes']! as int,
      overdueReminderMinutes: reminderRule['overdueMinutes']! as int,
      escalationReminderMinutes: reminderRule['escalationMinutes']! as int,
      paused: json['pausedAt'] != null,
      version: json['version']! as int,
    );
  }

  final String id;
  final String petId;
  final String name;
  final String taskType;
  final String scheduleType;
  final String localTime;
  final int windowMinutes;
  final int upcomingReminderMinutes;
  final int overdueReminderMinutes;
  final int escalationReminderMinutes;
  final bool paused;
  final int version;
}

class HouseholdRepository {
  HouseholdRepository(this._api);
  final ApiClient _api;

  Future<List<HouseholdSummary>> list() async {
    final response = await _api.dio.get<List<dynamic>>('/households');
    return response.data!
        .cast<Map<String, dynamic>>()
        .map(
          (item) => HouseholdSummary(
            id: item['id'] as String,
            name: item['name'] as String,
            role: item['role'] as String,
          ),
        )
        .toList();
  }

  Future<String> createHousehold(String name) async {
    final response = await _api.dio.post<Map<String, dynamic>>(
      '/households',
      data: {'name': name},
    );
    return response.data!['id'] as String;
  }

  Future<HouseholdDetail> getHousehold(String householdId) async {
    final response = await _api.dio.get<Map<String, dynamic>>(
      '/households/$householdId',
    );
    final data = response.data!;
    return HouseholdDetail(
      id: data['id'] as String,
      name: data['name'] as String,
      role: data['role'] as String,
      version: data['version'] as int,
    );
  }

  Future<void> requestHouseholdDeletion(HouseholdDetail household) async {
    await _api.dio.post<Map<String, dynamic>>(
      '/households/${household.id}/delete',
      data: {
        'requestId': const Uuid().v4(),
        'expectedVersion': household.version,
        'confirmationName': household.name,
        'exportAcknowledged': true,
      },
    );
  }

  Future<String> createPet(
    String householdId,
    String name,
    String species,
  ) async {
    final response = await _api.dio.post<Map<String, dynamic>>(
      '/households/$householdId/pets',
      data: {'name': name, 'species': species},
    );
    return response.data!['id'] as String;
  }

  Future<List<PetDetail>> listPets(String householdId) async {
    final response = await _api.dio.get<List<dynamic>>(
      '/households/$householdId/pets',
    );
    return response.data!
        .cast<Map<String, dynamic>>()
        .map(
          (item) => PetDetail(
            id: item['id'] as String,
            name: item['name'] as String,
            species: item['species'] as String,
            version: item['version'] as int,
            birthDate: item['birthDate'] == null
                ? null
                : DateTime.parse(item['birthDate'] as String),
            weightGrams: item['weightGrams'] as int?,
          ),
        )
        .toList();
  }

  Future<void> updatePet(
    String householdId,
    PetDetail pet, {
    required String name,
    required String species,
    DateTime? birthDate,
    int? weightGrams,
  }) async {
    await _api.dio.patch<Map<String, dynamic>>(
      '/households/$householdId/pets/${pet.id}',
      data: {
        'expectedVersion': pet.version,
        'name': name,
        'species': species,
        'birthDate': ?birthDate?.toIso8601String().substring(0, 10),
        'weightGrams': ?weightGrams,
      },
    );
  }

  Future<void> deletePet(String householdId, PetDetail pet) async {
    await _api.dio.post<Map<String, dynamic>>(
      '/households/$householdId/pets/${pet.id}/delete',
      data: {
        'requestId': const Uuid().v4(),
        'expectedVersion': pet.version,
        'confirmationName': pet.name,
      },
    );
  }

  Future<void> createPlan({
    required String householdId,
    required String petId,
    required String name,
    required String taskType,
    required String riskLevel,
    required String localTime,
    String scheduleType = 'DAILY_FIXED',
    List<int>? weekdays,
    int? dayOfMonth,
    DateTime? startDate,
    DateTime? endDate,
    String assignmentMode = 'EVERYONE',
    String? assigneeUserId,
    List<String>? assigneeUserIds,
    int windowMinutes = 60,
    int upcomingReminderMinutes = 5,
    int overdueReminderMinutes = 15,
    int escalationReminderMinutes = 30,
    String? medicationVersionId,
  }) async {
    final now = startDate ?? DateTime.now();
    final assignedIds =
        assigneeUserIds ??
        (assigneeUserId == null ? <String>[] : [assigneeUserId]);
    final date =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await _api.dio.post<Map<String, dynamic>>(
      '/households/$householdId/care-plans',
      data: {
        'petId': petId,
        'medicationVersionId': ?medicationVersionId,
        'assignmentMode': assignmentMode,
        'assigneeUserId': assignedIds.firstOrNull,
        'assigneeUserIds': assignedIds,
        'name': name,
        'taskType': taskType,
        'riskLevel': riskLevel,
        'timezone': 'Asia/Shanghai',
        'scheduleType': scheduleType,
        'localTime': localTime,
        'windowMinutes': windowMinutes,
        'weekdays': ?weekdays,
        'dayOfMonth': ?dayOfMonth,
        'startDate': date,
        'endDate': ?endDate?.toIso8601String().substring(0, 10),
        'upcomingReminderMinutes': upcomingReminderMinutes,
        'overdueReminderMinutes': overdueReminderMinutes,
        'escalationReminderMinutes': escalationReminderMinutes,
      },
    );
  }

  Future<void> createBreakfastPlan(
    String householdId,
    String petId,
    String localTime,
  ) => createPlan(
    householdId: householdId,
    petId: petId,
    name: '早餐',
    taskType: 'FEEDING',
    riskLevel: 'MEDIUM',
    localTime: localTime,
  );

  Future<List<CarePlanDetail>> listPlans(String householdId) async {
    try {
      final response = await _api.dio.get<List<dynamic>>(
        '/households/$householdId/care-plans',
      );
      return response.data!
          .cast<Map<String, dynamic>>()
          .map(CarePlanDetail.fromJson)
          .toList();
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<void> updatePlan(
    String householdId,
    CarePlanDetail plan, {
    String? name,
    String? localTime,
    int? windowMinutes,
    int? upcomingReminderMinutes,
    int? overdueReminderMinutes,
    int? escalationReminderMinutes,
    bool? paused,
  }) async {
    try {
      await _api.dio.patch<Map<String, dynamic>>(
        '/households/$householdId/care-plans/${plan.id}',
        data: {
          'expectedVersion': plan.version,
          'name': ?name,
          'localTime': ?localTime,
          'windowMinutes': ?windowMinutes,
          'upcomingReminderMinutes': ?upcomingReminderMinutes,
          'overdueReminderMinutes': ?overdueReminderMinutes,
          'escalationReminderMinutes': ?escalationReminderMinutes,
          'paused': ?paused,
        },
      );
    } catch (error) {
      throw _api.mapError(error);
    }
  }

  Future<String> createMedication({
    required String householdId,
    required String petId,
    required String name,
    required String doseValue,
    required String doseUnit,
  }) async {
    final response = await _api.dio.post<Map<String, dynamic>>(
      '/households/$householdId/medications',
      data: {
        'requestId': const Uuid().v4(),
        'petId': petId,
        'name': name,
        'doseValue': doseValue,
        'doseUnit': doseUnit,
        'administrationRoute': 'ORAL',
      },
    );
    final current = response.data!['currentVersion']! as Map<String, dynamic>;
    return current['id'] as String;
  }

  Future<Map<String, dynamic>> createInvitation(String householdId) async {
    final response = await _api.dio.post<Map<String, dynamic>>(
      '/households/$householdId/invitations',
      data: {
        'requestId': const Uuid().v4(),
        'role': 'MEMBER',
        'expiresInHours': 24,
      },
    );
    return response.data!;
  }

  Future<List<ActiveInvitation>> activeInvitations(String householdId) async {
    final response = await _api.dio.get<List<dynamic>>(
      '/households/$householdId/invitations',
    );
    return response.data!
        .cast<Map<String, dynamic>>()
        .map(ActiveInvitation.fromJson)
        .toList();
  }

  Future<void> revokeInvitation(String householdId, String invitationId) async {
    final path = '/households/$householdId/invitations/$invitationId/revoke';
    await _api.dio.post<Map<String, dynamic>>(
      path,
      data: {
        'requestId': const Uuid().v5(
          Namespace.url.value,
          'https://hepet.app$path',
        ),
      },
    );
  }

  Future<Map<String, dynamic>> previewInvitation({
    String? token,
    String? code,
  }) async {
    final response = await _api.dio.get<Map<String, dynamic>>(
      '/invitations/preview',
      queryParameters: {'token': ?token, 'code': ?code},
      options: Options(extra: {'public': true}),
    );
    return response.data!;
  }

  Future<String> acceptInvitation({String? token, String? code}) async {
    final response = await _api.dio.post<Map<String, dynamic>>(
      '/invitations/accept',
      data: {'requestId': const Uuid().v4(), 'token': ?token, 'code': ?code},
    );
    return response.data!['householdId'] as String;
  }

  Future<List<HouseholdMember>> listMembers(String householdId) async {
    final response = await _api.dio.get<List<dynamic>>(
      '/households/$householdId/members',
    );
    return response.data!.cast<Map<String, dynamic>>().map((item) {
      final user = item['user']! as Map<String, dynamic>;
      return HouseholdMember(
        userId: user['id'] as String,
        nickname: user['nickname'] as String,
        role: item['role'] as String,
        version: item['version'] as int,
      );
    }).toList();
  }

  Future<void> updateMemberRole(
    String householdId,
    HouseholdMember member,
    String role,
  ) async {
    await _api.dio.patch<Map<String, dynamic>>(
      '/households/$householdId/members/${member.userId}/role',
      data: {
        'requestId': const Uuid().v4(),
        'expectedVersion': member.version,
        'role': role,
      },
    );
  }

  Future<void> revokeMember(String householdId, HouseholdMember member) async {
    await _api.dio.post<Map<String, dynamic>>(
      '/households/$householdId/members/${member.userId}/revoke',
      data: {'requestId': const Uuid().v4(), 'expectedVersion': member.version},
    );
  }

  Future<void> logout() async {
    try {
      await _api.dio.post<void>('/auth/logout');
    } on DioException {
      // Local credential removal remains available when the network is down.
    }
  }

  Future<String> exportCsv(String householdId) async {
    final response = await _api.dio.get<String>(
      '/households/$householdId/exports/care-data.csv',
      options: Options(responseType: ResponseType.plain),
    );
    return response.data ?? '';
  }

  Future<void> setHouseholdNotifications(String householdId, bool enabled) =>
      setNotificationPreference(householdId, enabled: enabled);

  Future<List<NotificationPreference>> listNotificationPreferences(
    String householdId,
  ) async {
    final response = await _api.dio.get<List<dynamic>>(
      '/households/$householdId/notification-preferences',
    );
    return response.data!.cast<Map<String, dynamic>>().map((item) {
      return NotificationPreference(
        petId: item['petId'] as String?,
        taskType: item['taskType'] as String?,
        enabled: item['enabled'] as bool,
        version: item['version'] as int,
      );
    }).toList();
  }

  Future<void> setNotificationPreference(
    String householdId, {
    String? petId,
    String? taskType,
    required bool enabled,
  }) async {
    final preferences = await listNotificationPreferences(householdId);
    final existing = preferences
        .where((item) => item.petId == petId && item.taskType == taskType)
        .firstOrNull;
    await _api.dio.put<Map<String, dynamic>>(
      '/households/$householdId/notification-preferences',
      data: {
        'requestId': const Uuid().v4(),
        'petId': ?petId,
        'taskType': ?taskType,
        'enabled': enabled,
        'expectedVersion': ?existing?.version,
      },
    );
  }

  Future<void> requestAccountDeletion() async {
    await _api.dio.post<Map<String, dynamic>>(
      '/account/deletion',
      data: {'requestId': const Uuid().v4(), 'confirmationText': '注销账号'},
    );
  }

  Future<void> withdrawPrivacyConsent() async {
    await _api.dio.post<Map<String, dynamic>>(
      '/account/privacy-consent/withdraw',
      data: {'requestId': const Uuid().v4()},
    );
  }

  Future<List<LoginDevice>> listDevices() async {
    final response = await _api.dio.get<List<dynamic>>('/devices');
    return response.data!
        .cast<Map<String, dynamic>>()
        .map(
          (item) => LoginDevice(
            id: item['id'] as String,
            platform: item['platform'] as String,
            current: item['current'] as bool,
            lastSeenAt: DateTime.parse(item['lastSeenAt'] as String),
            revoked: item['revokedAt'] != null,
          ),
        )
        .toList();
  }

  Future<void> revokeDevice(String deviceId) async {
    await _api.dio.post<Map<String, dynamic>>(
      '/devices/$deviceId/revoke',
      data: {'requestId': const Uuid().v4()},
    );
  }
}
