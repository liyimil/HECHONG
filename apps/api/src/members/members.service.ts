import { createHash } from 'node:crypto';
import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { MembershipRole, MembershipStatus, Prisma, PrismaService } from '@hepet/database';
import type { RevokeMemberDto } from './dto/revoke-member.dto';
import type { UpdateMemberRoleDto } from './dto/update-member-role.dto';

const memberManagerRoles: MembershipRole[] = [MembershipRole.CREATOR, MembershipRole.ADMIN];

export interface MemberMutationResponse {
  id: string;
  userId: string;
  householdId: string;
  role: MembershipRole;
  status: MembershipStatus;
  version: number;
  revokedAt: string | null;
}

@Injectable()
export class MembersService {
  constructor(private readonly prisma: PrismaService) {}

  async list(userId: string, householdId: string) {
    await this.requireMembership(this.prisma, userId, householdId);
    return this.prisma.membership.findMany({
      where: { householdId, status: MembershipStatus.ACTIVE },
      orderBy: [{ role: 'asc' }, { joinedAt: 'asc' }],
      select: {
        id: true,
        role: true,
        status: true,
        version: true,
        joinedAt: true,
        user: { select: { id: true, nickname: true, avatarUrl: true } },
      },
    });
  }

  async updateRole(
    userId: string,
    householdId: string,
    targetUserId: string,
    input: UpdateMemberRoleDto,
  ): Promise<MemberMutationResponse> {
    const requestHash = this.requestHash('UPDATE_ROLE', householdId, targetUserId, input);
    return this.prisma.$transaction(async (transaction) => {
      const actor = await this.requireMembership(
        transaction,
        userId,
        householdId,
        memberManagerRoles,
      );
      const prior = await this.findPrior(transaction, userId, input.requestId, requestHash);
      if (prior) return prior;
      const target = await this.findTarget(transaction, householdId, targetUserId);
      this.assertCanManage(actor.role, target.role, input.role);

      const changed = await transaction.membership.updateMany({
        where: {
          id: target.id,
          status: MembershipStatus.ACTIVE,
          version: input.expectedVersion,
        },
        data: { role: MembershipRole[input.role], version: { increment: 1 } },
      });
      if (changed.count !== 1) {
        throw new ConflictException({
          code: 'MEMBERSHIP_VERSION_CONFLICT',
          message: 'Membership changed; refresh before retrying',
        });
      }
      const membership = await transaction.membership.findUniqueOrThrow({
        where: { id: target.id },
      });
      return this.finalize(
        transaction,
        userId,
        membership,
        'MEMBERSHIP_ROLE_UPDATED',
        requestHash,
        input.requestId,
        {
          role: target.role,
        },
      );
    });
  }

  async revoke(
    userId: string,
    householdId: string,
    targetUserId: string,
    input: RevokeMemberDto,
  ): Promise<MemberMutationResponse> {
    const requestHash = this.requestHash('REVOKE', householdId, targetUserId, input);
    return this.prisma.$transaction(async (transaction) => {
      const actor = await this.requireMembership(
        transaction,
        userId,
        householdId,
        memberManagerRoles,
      );
      const prior = await this.findPrior(transaction, userId, input.requestId, requestHash);
      if (prior) return prior;
      if (userId === targetUserId) {
        throw new ForbiddenException('Use the leave-household flow to remove your own membership');
      }
      const target = await this.findTarget(transaction, householdId, targetUserId);
      this.assertCanManage(actor.role, target.role);

      const revokedAt = new Date();
      const changed = await transaction.membership.updateMany({
        where: {
          id: target.id,
          status: MembershipStatus.ACTIVE,
          version: input.expectedVersion,
        },
        data: {
          status: MembershipStatus.REVOKED,
          revokedAt,
          version: { increment: 1 },
        },
      });
      if (changed.count !== 1) {
        throw new ConflictException({
          code: 'MEMBERSHIP_VERSION_CONFLICT',
          message: 'Membership changed; refresh before retrying',
        });
      }
      const membership = await transaction.membership.findUniqueOrThrow({
        where: { id: target.id },
      });
      return this.finalize(
        transaction,
        userId,
        membership,
        'MEMBERSHIP_REVOKED',
        requestHash,
        input.requestId,
        {
          role: target.role,
          status: target.status,
        },
      );
    });
  }

  private async requireMembership(
    database: Prisma.TransactionClient | PrismaService,
    userId: string,
    householdId: string,
    allowedRoles?: MembershipRole[],
  ) {
    const membership = await database.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { id: true, role: true },
    });
    if (!membership) throw new NotFoundException('Household does not exist or is not visible');
    if (allowedRoles && !allowedRoles.includes(membership.role)) {
      throw new ForbiddenException('Current role cannot manage household members');
    }
    return membership;
  }

  private async findTarget(
    transaction: Prisma.TransactionClient,
    householdId: string,
    targetUserId: string,
  ) {
    const target = await transaction.membership.findFirst({
      where: { householdId, userId: targetUserId, status: MembershipStatus.ACTIVE },
    });
    if (!target) throw new NotFoundException('Active household member does not exist');
    return target;
  }

  private assertCanManage(
    actorRole: MembershipRole,
    targetRole: MembershipRole,
    nextRole?: 'ADMIN' | 'MEMBER' | 'READ_ONLY',
  ): void {
    if (targetRole === MembershipRole.CREATOR) {
      throw new ForbiddenException('The household creator cannot be modified or removed');
    }
    if (
      actorRole !== MembershipRole.CREATOR &&
      (targetRole === MembershipRole.ADMIN || nextRole === 'ADMIN')
    ) {
      throw new ForbiddenException('Only the creator can manage administrator access');
    }
  }

  private async finalize(
    transaction: Prisma.TransactionClient,
    actorUserId: string,
    membership: {
      id: string;
      userId: string;
      householdId: string;
      role: MembershipRole;
      status: MembershipStatus;
      version: number;
      revokedAt: Date | null;
    },
    action: string,
    requestHash: string,
    requestId: string,
    beforeData: Prisma.InputJsonObject,
  ): Promise<MemberMutationResponse> {
    const household = await transaction.household.update({
      where: { id: membership.householdId },
      data: { changeSeq: { increment: 1 } },
      select: { changeSeq: true },
    });
    await transaction.changeEvent.create({
      data: {
        householdId: membership.householdId,
        seq: household.changeSeq,
        resourceType: 'MEMBERSHIP',
        resourceId: membership.id,
        resourceVer: membership.version,
        changeType: action.replace('MEMBERSHIP_', ''),
      },
    });
    const response = this.response(membership);
    await transaction.auditLog.create({
      data: {
        householdId: membership.householdId,
        actorUserId,
        action,
        resourceType: 'MEMBERSHIP',
        resourceId: membership.id,
        beforeData,
        afterData: response as unknown as Prisma.InputJsonObject,
      },
    });
    await transaction.outboxEvent.create({
      data: {
        aggregateType: 'MEMBERSHIP',
        aggregateId: membership.id,
        eventType: action,
        payload: {
          householdId: membership.householdId,
          membershipId: membership.id,
          targetUserId: membership.userId,
          changeSequence: household.changeSeq.toString(),
        },
      },
    });
    await transaction.idempotencyRequest.create({
      data: {
        userId: actorUserId,
        requestId,
        requestHash,
        responseCode: 200,
        responseBody: response as unknown as Prisma.InputJsonObject,
        expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
      },
    });
    return response;
  }

  private response(membership: {
    id: string;
    userId: string;
    householdId: string;
    role: MembershipRole;
    status: MembershipStatus;
    version: number;
    revokedAt: Date | null;
  }): MemberMutationResponse {
    return {
      id: membership.id,
      userId: membership.userId,
      householdId: membership.householdId,
      role: membership.role,
      status: membership.status,
      version: membership.version,
      revokedAt: membership.revokedAt?.toISOString() ?? null,
    };
  }

  private requestHash(action: string, householdId: string, targetUserId: string, input: object) {
    return createHash('sha256')
      .update(
        JSON.stringify({
          action,
          householdId,
          targetUserId,
          input: Object.fromEntries(Object.entries(input).sort()),
        }),
      )
      .digest('hex');
  }

  private async findPrior(
    transaction: Prisma.TransactionClient,
    userId: string,
    requestId: string,
    requestHash: string,
  ): Promise<MemberMutationResponse | null> {
    const prior = await transaction.idempotencyRequest.findUnique({
      where: { userId_requestId: { userId, requestId } },
      select: { requestHash: true, responseBody: true },
    });
    if (!prior) return null;
    if (prior.requestHash !== requestHash) {
      throw new ConflictException('The requestId was already used for different input');
    }
    return prior.responseBody as unknown as MemberMutationResponse;
  }
}
