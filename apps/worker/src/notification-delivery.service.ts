import { randomUUID } from 'node:crypto';
import { Injectable, Logger, type OnModuleDestroy, type OnModuleInit } from '@nestjs/common';
import {
  CareTaskStatus,
  CareTaskType,
  MembershipRole,
  MembershipStatus,
  NotificationStatus,
  PrismaService,
  TaskRiskLevel,
} from '@hepet/database';
import { PushProvider, type PushMessage } from './push.provider';

const deliveryIntervalMs = 15_000;
const terminalTaskStatuses: CareTaskStatus[] = [
  CareTaskStatus.COMPLETED,
  CareTaskStatus.SKIPPED,
  CareTaskStatus.CANCELED,
];

@Injectable()
export class NotificationDeliveryService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(NotificationDeliveryService.name);
  private timer?: NodeJS.Timeout;
  private running = false;

  constructor(
    private readonly prisma: PrismaService,
    private readonly pushProvider: PushProvider,
  ) {}

  async onModuleInit(): Promise<void> {
    await this.deliverDue();
    this.timer = setInterval(() => {
      void this.deliverDue().catch((error: Error) =>
        this.logger.error('Notification delivery poll failed', error.name),
      );
    }, deliveryIntervalMs);
    this.timer.unref();
    this.logger.log('Notification delivery worker is ready');
  }

  onModuleDestroy(): void {
    if (this.timer) clearInterval(this.timer);
  }

  async deliverDue(now = new Date()): Promise<number> {
    if (this.running) return 0;
    this.running = true;
    try {
      const claimId = randomUUID();
      await this.recoverStalled(now);
      const due = await this.prisma.notification.findMany({
        where: {
          status: NotificationStatus.SCHEDULED,
          scheduledAt: { lte: now },
          OR: [{ retryAt: null }, { retryAt: { lte: now } }],
        },
        orderBy: { scheduledAt: 'asc' },
        take: 100,
        select: { id: true },
      });
      const batches = new Map<
        string,
        Array<{
          notificationId: string;
          message: PushMessage;
          attempts: number;
        }>
      >();
      for (const candidate of due) {
        const claimed = await this.claim(candidate.id, now, claimId);
        if (!claimed) continue;
        const key = claimed.mergeKey ?? `single:${claimed.notificationId}`;
        const batch = batches.get(key) ?? [];
        batch.push(claimed);
        batches.set(key, batch);
      }

      let sent = 0;
      for (const claimed of batches.values()) {
        // Other batches may have spent seconds in the provider. Re-read the
        // task immediately before building this message, including merged IDs.
        const current = await this.prisma.notification
          .findMany({
            where: {
              id: { in: claimed.map((item) => item.notificationId) },
              status: NotificationStatus.CLAIMED,
              claimId,
            },
            select: { id: true, task: { select: { status: true, version: true } } },
          })
          .catch(async (error: Error) => {
            // No provider call has been made. Release this batch for a fresh
            // claim rather than leaving it in SENDING or sending unverified data.
            await this.prisma.notification.updateMany({
              where: {
                id: { in: claimed.map((item) => item.notificationId) },
                status: NotificationStatus.CLAIMED,
                claimId,
              },
              data: {
                status: NotificationStatus.SCHEDULED,
                claimId: null,
                lastErrorCode: 'PRE_SEND_CHECK_FAILED',
              },
            });
            this.logger.warn('Pre-send check failed', error.name);
            return null;
          });
        if (!current) continue;
        const byId = new Map(current.map((row) => [row.id, row]));
        const eligible = claimed.filter((item) => {
          const row = byId.get(item.notificationId);
          if (!row) return false;
          if (!item.message.data.taskId) return true;
          return (
            !!row.task &&
            !terminalTaskStatuses.includes(row.task.status) &&
            String(row.task.version) === item.message.data.taskVersion
          );
        });
        const canceled = claimed.filter((item) => !eligible.includes(item));
        if (canceled.length > 0) {
          await this.prisma.notification.updateMany({
            where: {
              id: { in: canceled.map((item) => item.notificationId) },
              status: NotificationStatus.CLAIMED,
              claimId,
            },
            data: {
              status: NotificationStatus.CANCELED,
              claimId: null,
              canceledAt: new Date(),
              lastErrorCode: 'TASK_CHANGED_BEFORE_SEND',
            },
          });
        }
        if (!eligible.length) continue;
        // A prior worker may resume after its claim expired. Only the current
        // owner can cross the provider boundary, even for a partial batch.
        const started = await this.prisma.notification.updateManyAndReturn({
          where: {
            id: { in: eligible.map((item) => item.notificationId) },
            status: NotificationStatus.CLAIMED,
            claimId,
          },
          data: { status: NotificationStatus.SENDING, attempts: { increment: 1 } },
          select: { id: true },
        });
        const ids = started.map((row) => row.id);
        const batch = eligible.filter((item) => ids.includes(item.notificationId));
        const first = batch[0];
        if (!first) continue;
        const message =
          batch.length === 1
            ? first.message
            : {
                ...first.message,
                body: `有 ${batch.length} 项家庭照护任务需要处理，请打开和宠查看最新状态。`,
                data: {
                  householdId: String(first.message.data.householdId),
                  merged: true,
                },
              };
        try {
          await this.pushProvider.send(message);
        } catch (error) {
          const retry = batch.every((item) => item.attempts < 5);
          await this.prisma.notification.updateMany({
            where: { id: { in: ids }, status: NotificationStatus.SENDING, claimId },
            data: {
              claimId: null,
              status: retry ? NotificationStatus.SCHEDULED : NotificationStatus.FAILED,
              retryAt: retry ? new Date(Date.now() + 60_000) : null,
              lastErrorCode: 'PROVIDER_ERROR',
            },
          });
          this.logger.error(`Push delivery failed for ${batch.length} notification(s)`, {
            exceptionName: error instanceof Error ? error.name : 'UnknownException',
          });
          continue;
        }
        // A failed receipt write is not a failed provider call.
        await this.prisma.notification.updateMany({
          where: { id: { in: ids }, status: NotificationStatus.SENDING, claimId },
          data: {
            status: NotificationStatus.SENT,
            claimId: null,
            sentAt: new Date(),
            lastErrorCode: null,
          },
        });
        sent += batch.length;
      }
      return sent;
    } finally {
      this.running = false;
    }
  }

  private async recoverStalled(now: Date): Promise<void> {
    const expired = { lt: new Date(now.getTime() - 60_000) };
    await this.prisma.notification.updateMany({
      where: { status: NotificationStatus.CLAIMED, updatedAt: expired },
      data: { status: NotificationStatus.SCHEDULED, claimId: null, lastErrorCode: 'CLAIM_EXPIRED' },
    });
    await this.prisma.notification.updateMany({
      where: { status: NotificationStatus.SENDING, updatedAt: expired },
      data: { status: NotificationStatus.FAILED, claimId: null, lastErrorCode: 'DELIVERY_UNKNOWN' },
    });
  }

  private async claim(
    notificationId: string,
    now: Date,
    claimId: string,
  ): Promise<{
    notificationId: string;
    message: PushMessage;
    attempts: number;
    mergeKey: string | null;
  } | null> {
    return this.prisma.$transaction(async (transaction) => {
      const notification = await transaction.notification.findUnique({
        where: { id: notificationId },
        include: {
          task: true,
          recipient: {
            select: {
              devices: {
                where: { revokedAt: null, pushTokenHash: { not: null } },
                select: { id: true },
              },
            },
          },
        },
      });
      if (!notification || notification.status !== NotificationStatus.SCHEDULED) return null;
      const payload = notification.payload;
      const version =
        payload && typeof payload === 'object' && !Array.isArray(payload)
          ? payload.taskVersion
          : undefined;
      const stale =
        notification.task && typeof version === 'number' && version !== notification.task.version;
      const terminal = notification.task && terminalTaskStatuses.includes(notification.task.status);
      if (terminal || stale) {
        await transaction.notification.update({
          where: { id: notification.id },
          data: {
            status: NotificationStatus.CANCELED,
            canceledAt: now,
            lastErrorCode: terminal ? 'TASK_TERMINAL' : 'TASK_VERSION_CHANGED',
          },
        });
        return null;
      }
      const membership = await transaction.membership.findFirst({
        where: {
          userId: notification.recipientUserId,
          householdId: notification.householdId,
          status: MembershipStatus.ACTIVE,
          ...(notification.task ? { role: { not: MembershipRole.READ_ONLY } } : {}),
        },
        select: { id: true },
      });
      if (!membership || notification.recipient.devices.length === 0) {
        await transaction.notification.update({
          where: { id: notification.id },
          data: {
            status: NotificationStatus.CANCELED,
            canceledAt: now,
            lastErrorCode: membership ? 'NO_ACTIVE_DEVICE' : 'MEMBERSHIP_INACTIVE',
          },
        });
        return null;
      }
      if (notification.task) {
        const preferences = await transaction.notificationPreference.findMany({
          where: {
            userId: notification.recipientUserId,
            householdId: notification.householdId,
            OR: [{ petId: null }, { petId: notification.task.petId }],
            AND: [{ OR: [{ taskType: null }, { taskType: notification.task.taskType }] }],
          },
        });
        const effective = preferences.sort(
          (left, right) =>
            Number(right.petId !== null) +
            Number(right.taskType !== null) -
            Number(left.petId !== null) -
            Number(left.taskType !== null),
        )[0];
        if (effective?.enabled === false) {
          await transaction.notification.update({
            where: { id: notification.id },
            data: {
              status: NotificationStatus.CANCELED,
              canceledAt: now,
              lastErrorCode: 'PREFERENCE_DISABLED',
            },
          });
          return null;
        }
      }
      const claimed = await transaction.notification.updateMany({
        where: {
          id: notification.id,
          status: NotificationStatus.SCHEDULED,
          scheduledAt: { lte: now },
          OR: [{ retryAt: null }, { retryAt: { lte: now } }],
        },
        data: { status: NotificationStatus.CLAIMED, claimId, retryAt: null },
      });
      if (claimed.count !== 1) return null;
      const task = notification.task;
      return {
        notificationId: notification.id,
        attempts: notification.attempts + 1,
        mergeKey:
          task?.taskType === CareTaskType.MEDICATION
            ? null
            : `${notification.recipientUserId}:${notification.householdId}:${Math.floor(
                notification.scheduledAt.getTime() / 60_000,
              )}`,
        message: {
          recipientUserId: notification.recipientUserId,
          deviceIds: notification.recipient.devices.map((device) => device.id),
          title: task?.riskLevel === TaskRiskLevel.HIGH ? '高风险照护任务提醒' : '宠物照护提醒',
          body: '有一项家庭照护任务需要处理，请打开和宠查看最新状态。',
          data: {
            householdId: notification.householdId,
            notificationId: notification.id,
            ...(notification.taskId ? { taskId: notification.taskId } : {}),
            ...(task ? { taskVersion: String(task.version) } : {}),
            requiresConfirmation: task?.riskLevel === TaskRiskLevel.HIGH,
          },
        },
      };
    });
  }
}
