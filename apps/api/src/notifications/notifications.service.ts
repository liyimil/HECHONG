import { createHash } from 'node:crypto';
import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import {
  CareTaskStatus,
  CareTaskType,
  MembershipStatus,
  NotificationStatus,
  Prisma,
  PrismaService,
} from '@hepet/database';
import type { SetNotificationPreferenceDto } from './dto/set-notification-preference.dto';
import type { SnoozeNotificationDto } from './dto/snooze-notification.dto';

export interface NotificationPreferenceResponse {
  id: string;
  householdId: string;
  petId: string | null;
  taskType: CareTaskType | null;
  scopeKey: string;
  enabled: boolean;
  version: number;
}

const terminalTaskStatuses: CareTaskStatus[] = [
  CareTaskStatus.COMPLETED,
  CareTaskStatus.SKIPPED,
  CareTaskStatus.CANCELED,
];

@Injectable()
export class NotificationsService {
  constructor(private readonly prisma: PrismaService) {}

  async listPreferences(userId: string, householdId: string) {
    await this.requireMembership(this.prisma, userId, householdId);
    return this.prisma.notificationPreference.findMany({
      where: { userId, householdId },
      orderBy: [{ petId: 'asc' }, { taskType: 'asc' }],
    });
  }

  async setPreference(
    userId: string,
    householdId: string,
    input: SetNotificationPreferenceDto,
  ): Promise<NotificationPreferenceResponse> {
    const scopeKey = this.scopeKey(householdId, input.petId, input.taskType);
    const requestHash = createHash('sha256')
      .update(
        JSON.stringify({
          householdId,
          petId: input.petId ?? null,
          taskType: input.taskType ?? null,
          enabled: input.enabled,
          expectedVersion: input.expectedVersion ?? null,
        }),
      )
      .digest('hex');
    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId);
      const prior = await transaction.idempotencyRequest.findUnique({
        where: { userId_requestId: { userId, requestId: input.requestId } },
        select: { requestHash: true, responseBody: true },
      });
      if (prior) {
        if (prior.requestHash !== requestHash) {
          throw new ConflictException('The requestId was already used for different input');
        }
        return prior.responseBody as unknown as NotificationPreferenceResponse;
      }
      if (input.petId) {
        const pet = await transaction.pet.findFirst({
          where: { id: input.petId, householdId, deletedAt: null },
          select: { id: true },
        });
        if (!pet) throw new NotFoundException('Pet does not exist in this household');
      }
      const existing = await transaction.notificationPreference.findUnique({
        where: { userId_scopeKey: { userId, scopeKey } },
      });
      let preference;
      if (existing) {
        if (input.expectedVersion === undefined) {
          throw new ConflictException('expectedVersion is required to update a preference');
        }
        const changed = await transaction.notificationPreference.updateMany({
          where: { id: existing.id, version: input.expectedVersion },
          data: { enabled: input.enabled, version: { increment: 1 } },
        });
        if (changed.count !== 1) {
          throw new ConflictException({
            code: 'PREFERENCE_VERSION_CONFLICT',
            message: 'Notification preference changed; refresh before retrying',
          });
        }
        preference = await transaction.notificationPreference.findUniqueOrThrow({
          where: { id: existing.id },
        });
      } else {
        preference = await transaction.notificationPreference.create({
          data: {
            userId,
            householdId,
            ...(input.petId ? { petId: input.petId } : {}),
            ...(input.taskType ? { taskType: CareTaskType[input.taskType] } : {}),
            scopeKey,
            enabled: input.enabled,
          },
        });
      }
      const response = this.response(preference);
      const household = await transaction.household.update({
        where: { id: householdId },
        data: { changeSeq: { increment: 1 } },
        select: { changeSeq: true },
      });
      await transaction.changeEvent.create({
        data: {
          householdId,
          seq: household.changeSeq,
          resourceType: 'NOTIFICATION_PREFERENCE',
          resourceId: preference.id,
          resourceVer: preference.version,
          changeType: existing ? 'UPDATED' : 'CREATED',
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId,
          actorUserId: userId,
          action: existing ? 'NOTIFICATION_PREFERENCE_UPDATED' : 'NOTIFICATION_PREFERENCE_CREATED',
          resourceType: 'NOTIFICATION_PREFERENCE',
          resourceId: preference.id,
          afterData: response as unknown as Prisma.InputJsonObject,
        },
      });
      await transaction.outboxEvent.create({
        data: {
          aggregateType: 'NOTIFICATION_PREFERENCE',
          aggregateId: preference.id,
          eventType: existing
            ? 'NOTIFICATION_PREFERENCE_UPDATED'
            : 'NOTIFICATION_PREFERENCE_CREATED',
          payload: {
            householdId,
            preferenceId: preference.id,
            changeSequence: household.changeSeq.toString(),
          },
        },
      });
      await transaction.idempotencyRequest.create({
        data: {
          userId,
          requestId: input.requestId,
          requestHash,
          responseCode: 200,
          responseBody: response as unknown as Prisma.InputJsonObject,
          expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
        },
      });
      return response;
    });
  }

  async snooze(userId: string, notificationId: string, input: SnoozeNotificationDto) {
    const requestHash = createHash('sha256')
      .update(JSON.stringify({ notificationId, minutes: input.minutes }))
      .digest('hex');
    return this.prisma.$transaction(async (transaction) => {
      const notification = await transaction.notification.findFirst({
        where: { id: notificationId, recipientUserId: userId },
        include: { task: true },
      });
      if (!notification) throw new NotFoundException('Notification does not exist');
      await this.requireMembership(transaction, userId, notification.householdId);
      const prior = await transaction.idempotencyRequest.findUnique({
        where: { userId_requestId: { userId, requestId: input.requestId } },
        select: { requestHash: true, responseBody: true },
      });
      if (prior) {
        if (prior.requestHash !== requestHash) {
          throw new ConflictException('The requestId was already used for different input');
        }
        return prior.responseBody;
      }
      const payload = notification.payload;
      const version =
        payload && typeof payload === 'object' && !Array.isArray(payload)
          ? payload.taskVersion
          : undefined;
      if (
        !notification.task ||
        terminalTaskStatuses.includes(notification.task.status) ||
        notification.status === NotificationStatus.CANCELED ||
        (typeof version === 'number' && version !== notification.task.version)
      ) {
        throw new ConflictException({
          code: 'TASK_NOT_REMINDABLE',
          message: 'The task no longer needs a reminder',
        });
      }
      const scheduledAt = new Date(Date.now() + input.minutes * 60 * 1000);
      const followUp = await transaction.notification.create({
        data: {
          householdId: notification.householdId,
          petId: notification.petId,
          taskId: notification.taskId,
          recipientUserId: userId,
          type: notification.type,
          status: NotificationStatus.SCHEDULED,
          scheduledAt,
          dedupeKey: `${notification.id}:snooze:${input.requestId}`,
          payload: notification.payload as Prisma.InputJsonValue,
        },
      });
      const response: Prisma.InputJsonObject = {
        notificationId: followUp.id,
        taskId: notification.task.id,
        scheduledAt: followUp.scheduledAt.toISOString(),
      };
      await transaction.auditLog.create({
        data: {
          householdId: notification.householdId,
          actorUserId: userId,
          action: 'NOTIFICATION_SNOOZED',
          resourceType: 'NOTIFICATION',
          resourceId: followUp.id,
          afterData: { taskId: notification.task.id, scheduledAt: scheduledAt.toISOString() },
        },
      });
      await transaction.idempotencyRequest.create({
        data: {
          userId,
          requestId: input.requestId,
          requestHash,
          responseCode: 200,
          responseBody: response,
          expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
        },
      });
      return response;
    });
  }

  private scopeKey(householdId: string, petId?: string, taskType?: string): string {
    return `household:${householdId}:pet:${petId ?? '*'}:task:${taskType ?? '*'}`;
  }

  private response(preference: {
    id: string;
    householdId: string;
    petId: string | null;
    taskType: CareTaskType | null;
    scopeKey: string;
    enabled: boolean;
    version: number;
  }): NotificationPreferenceResponse {
    return {
      id: preference.id,
      householdId: preference.householdId,
      petId: preference.petId,
      taskType: preference.taskType,
      scopeKey: preference.scopeKey,
      enabled: preference.enabled,
      version: preference.version,
    };
  }

  private async requireMembership(
    database: Prisma.TransactionClient | PrismaService,
    userId: string,
    householdId: string,
  ): Promise<void> {
    const membership = await database.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { id: true },
    });
    if (!membership) throw new NotFoundException('Household does not exist or is not visible');
  }
}
