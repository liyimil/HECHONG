import { Injectable, Logger, type OnModuleDestroy, type OnModuleInit } from '@nestjs/common';
import {
  CareTaskStatus,
  DeletionStatus,
  DeletionTargetType,
  MembershipStatus,
  type Prisma,
  PrismaService,
} from '@hepet/database';

const deletionIntervalMs = 15 * 60 * 1000;
const batchSize = 20;

@Injectable()
export class DeletionProcessorService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(DeletionProcessorService.name);
  private timer?: NodeJS.Timeout;
  private running = false;

  constructor(private readonly prisma: PrismaService) {}

  async onModuleInit(): Promise<void> {
    await this.processDueRequests();
    this.timer = setInterval(() => void this.processDueRequests(), deletionIntervalMs);
    this.timer.unref();
  }

  onModuleDestroy(): void {
    if (this.timer) clearInterval(this.timer);
  }

  async processDueRequests(now = new Date()): Promise<number> {
    if (this.running) return 0;
    this.running = true;
    try {
      const due = await this.prisma.deletionRequest.findMany({
        where: { status: DeletionStatus.REQUESTED, executeAfter: { lte: now } },
        orderBy: { executeAfter: 'asc' },
        take: batchSize,
        select: { id: true },
      });
      let completed = 0;
      for (const item of due) {
        const claimed = await this.prisma.deletionRequest.updateMany({
          where: { id: item.id, status: DeletionStatus.REQUESTED },
          data: { status: DeletionStatus.PROCESSING },
        });
        if (claimed.count !== 1) continue;
        try {
          await this.processOne(item.id, now);
          completed += 1;
        } catch (error) {
          await this.prisma.deletionRequest.updateMany({
            where: { id: item.id, status: DeletionStatus.PROCESSING },
            data: { status: DeletionStatus.BLOCKED },
          });
          this.logger.error(
            `Deletion request ${item.id} is blocked`,
            error instanceof Error ? error.stack : String(error),
          );
        }
      }
      return completed;
    } finally {
      this.running = false;
    }
  }

  private async processOne(id: string, completedAt: Date): Promise<void> {
    await this.prisma.$transaction(async (transaction) => {
      const request = await transaction.deletionRequest.findFirstOrThrow({
        where: { id, status: DeletionStatus.PROCESSING },
      });
      if (request.targetType === DeletionTargetType.ACCOUNT) {
        await this.eraseAccount(transaction, request.targetId, completedAt);
      } else {
        await this.eraseHousehold(transaction, request.targetId, completedAt);
      }
      await transaction.deletionRequest.update({
        where: { id },
        data: { status: DeletionStatus.COMPLETED, completedAt },
      });
    });
  }

  private async eraseAccount(
    transaction: Prisma.TransactionClient,
    userId: string,
    erasedAt: Date,
  ): Promise<void> {
    await transaction.device.deleteMany({ where: { userId } });
    await transaction.externalIdentity.deleteMany({ where: { userId } });
    await transaction.privacyConsent.deleteMany({ where: { userId } });
    await transaction.notificationPreference.deleteMany({ where: { userId } });
    await transaction.notification.deleteMany({ where: { recipientUserId: userId } });
    await transaction.idempotencyRequest.deleteMany({ where: { userId } });
    await transaction.membership.updateMany({
      where: { userId, status: MembershipStatus.ACTIVE },
      data: { status: MembershipStatus.REVOKED, revokedAt: erasedAt, version: { increment: 1 } },
    });
    await transaction.user.update({
      where: { id: userId },
      data: {
        phoneHash: null,
        nickname: '已注销用户',
        avatarUrl: null,
        deletionRequestedAt: erasedAt,
      },
    });
  }

  private async eraseHousehold(
    transaction: Prisma.TransactionClient,
    householdId: string,
    erasedAt: Date,
  ): Promise<void> {
    await transaction.invitation.deleteMany({ where: { householdId } });
    await transaction.notification.deleteMany({ where: { householdId } });
    await transaction.notificationPreference.deleteMany({ where: { householdId } });
    await transaction.attachment.updateMany({
      where: { householdId, status: { not: 'DELETED' } },
      data: { status: 'DELETED', deletedAt: erasedAt },
    });
    await transaction.membership.updateMany({
      where: { householdId, status: MembershipStatus.ACTIVE },
      data: { status: MembershipStatus.REVOKED, revokedAt: erasedAt, version: { increment: 1 } },
    });
    await transaction.pet.updateMany({
      where: { householdId },
      data: {
        name: '已删除宠物',
        avatarUrl: null,
        birthDate: null,
        weightGrams: null,
        deletedAt: erasedAt,
        version: { increment: 1 },
      },
    });
    await transaction.medication.updateMany({
      where: { householdId },
      data: { name: '已删除药物', archivedAt: erasedAt, version: { increment: 1 } },
    });
    await transaction.carePlan.updateMany({
      where: { householdId },
      data: { name: '已删除任务', pausedAt: erasedAt, version: { increment: 1 } },
    });
    await transaction.careTask.updateMany({
      where: {
        householdId,
        status: {
          in: [CareTaskStatus.SCHEDULED, CareTaskStatus.ACTIVE, CareTaskStatus.OVERDUE],
        },
      },
      data: { status: CareTaskStatus.CANCELED, version: { increment: 1 } },
    });
    await transaction.household.update({
      where: { id: householdId },
      data: {
        name: '已删除家庭',
        deletionRequestedAt: erasedAt,
        version: { increment: 1 },
      },
    });
  }
}
