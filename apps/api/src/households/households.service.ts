import { createHash } from 'node:crypto';
import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  DeletionTargetType,
  MembershipRole,
  MembershipStatus,
  Prisma,
  PrismaService,
} from '@hepet/database';
import type { DeleteHouseholdDto } from './dto/delete-household.dto';

@Injectable()
export class HouseholdsService {
  constructor(private readonly prisma: PrismaService) {}

  async create(userId: string, nameInput: string) {
    const name = nameInput.trim();
    return this.prisma.$transaction(async (transaction) => {
      const household = await transaction.household.create({
        data: {
          name,
          changeSeq: 1,
          memberships: {
            create: {
              userId,
              role: MembershipRole.CREATOR,
              status: MembershipStatus.ACTIVE,
            },
          },
        },
        select: { id: true, name: true, version: true, createdAt: true },
      });

      await transaction.changeEvent.create({
        data: {
          householdId: household.id,
          seq: 1,
          resourceType: 'HOUSEHOLD',
          resourceId: household.id,
          resourceVer: household.version,
          changeType: 'CREATED',
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId: household.id,
          actorUserId: userId,
          action: 'HOUSEHOLD_CREATED',
          resourceType: 'HOUSEHOLD',
          resourceId: household.id,
          afterData: { name: household.name, version: household.version },
        },
      });

      return { ...household, role: MembershipRole.CREATOR };
    });
  }

  async listForUser(userId: string) {
    const memberships = await this.prisma.membership.findMany({
      where: { userId, status: MembershipStatus.ACTIVE },
      orderBy: { joinedAt: 'asc' },
      select: {
        role: true,
        joinedAt: true,
        household: { select: { id: true, name: true, version: true, createdAt: true } },
      },
    });

    return memberships.map((membership) => ({
      ...membership.household,
      role: membership.role,
      joinedAt: membership.joinedAt,
    }));
  }

  async getForUser(userId: string, householdId: string) {
    const membership = await this.prisma.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: {
        role: true,
        joinedAt: true,
        household: { select: { id: true, name: true, version: true, createdAt: true } },
      },
    });

    if (!membership) {
      throw new NotFoundException('家庭不存在或无权访问');
    }

    return {
      ...membership.household,
      role: membership.role,
      joinedAt: membership.joinedAt,
    };
  }

  async delete(userId: string, householdId: string, input: DeleteHouseholdDto) {
    const requestHash = createHash('sha256')
      .update(JSON.stringify({ householdId, expectedVersion: input.expectedVersion }))
      .digest('hex');
    return this.prisma.$transaction(async (transaction) => {
      const membership = await transaction.membership.findFirst({
        where: { userId, householdId, status: MembershipStatus.ACTIVE },
        select: { role: true },
      });
      if (!membership) throw new NotFoundException('家庭不存在或无权访问');
      if (membership.role !== MembershipRole.CREATOR) {
        throw new ForbiddenException('Only the household creator can delete a household');
      }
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
      const household = await transaction.household.findUnique({ where: { id: householdId } });
      if (!household || household.deletionRequestedAt) {
        throw new ConflictException('Household is already pending deletion');
      }
      if (input.confirmationName !== household.name || !input.exportAcknowledged) {
        throw new ConflictException('Household name and export acknowledgement are required');
      }
      const requestedAt = new Date();
      const changed = await transaction.household.updateMany({
        where: { id: householdId, version: input.expectedVersion, deletionRequestedAt: null },
        data: {
          deletionRequestedAt: requestedAt,
          version: { increment: 1 },
          changeSeq: { increment: 1 },
        },
      });
      if (changed.count !== 1) {
        throw new ConflictException('Household changed; refresh before retrying deletion');
      }
      const updated = await transaction.household.findUniqueOrThrow({ where: { id: householdId } });
      await transaction.invitation.updateMany({
        where: { householdId, revokedAt: null },
        data: { revokedAt: requestedAt },
      });
      await transaction.notification.updateMany({
        where: { householdId, status: { in: ['SCHEDULED', 'CLAIMED'] } },
        data: { status: 'CANCELED', canceledAt: requestedAt, claimId: null },
      });
      await transaction.membership.updateMany({
        where: { householdId, status: MembershipStatus.ACTIVE },
        data: {
          status: MembershipStatus.REVOKED,
          revokedAt: requestedAt,
          version: { increment: 1 },
        },
      });
      const deletion = await transaction.deletionRequest.create({
        data: {
          requestedByUserId: userId,
          targetType: DeletionTargetType.HOUSEHOLD,
          targetId: householdId,
          executeAfter: new Date(requestedAt.getTime() + 7 * 24 * 60 * 60 * 1000),
        },
      });
      await transaction.changeEvent.create({
        data: {
          householdId,
          seq: updated.changeSeq,
          resourceType: 'HOUSEHOLD',
          resourceId: householdId,
          resourceVer: updated.version,
          changeType: 'DELETION_REQUESTED',
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId,
          actorUserId: userId,
          action: 'HOUSEHOLD_DELETION_REQUESTED',
          resourceType: 'HOUSEHOLD',
          resourceId: householdId,
          afterData: {
            requestedAt: requestedAt.toISOString(),
            executeAfter: deletion.executeAfter.toISOString(),
          },
        },
      });
      await transaction.outboxEvent.create({
        data: {
          aggregateType: 'HOUSEHOLD',
          aggregateId: householdId,
          eventType: 'HOUSEHOLD_DELETION_REQUESTED',
          payload: {
            householdId,
            deletionRequestId: deletion.id,
            changeSequence: updated.changeSeq.toString(),
          },
        },
      });
      const response: Prisma.InputJsonObject = {
        deletionRequestId: deletion.id,
        requestedAt: requestedAt.toISOString(),
        executeAfter: deletion.executeAfter.toISOString(),
      };
      await transaction.idempotencyRequest.create({
        data: {
          userId,
          requestId: input.requestId,
          requestHash,
          responseCode: 202,
          responseBody: response,
          expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
        },
      });
      return response;
    });
  }
}
