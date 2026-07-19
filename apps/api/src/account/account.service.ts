import { createHash } from 'node:crypto';
import {
  ConflictException,
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import {
  DeletionTargetType,
  MembershipRole,
  MembershipStatus,
  Prisma,
  PrismaService,
} from '@hepet/database';
import type { CurrentAuth } from '../auth/current-auth.decorator';
import type { RequestAccountDeletionDto } from './dto/request-account-deletion.dto';
import type { WithdrawPrivacyConsentDto } from './dto/withdraw-privacy-consent.dto';

@Injectable()
export class AccountService {
  constructor(private readonly prisma: PrismaService) {}

  async withdrawPrivacyConsent(userId: string, input: WithdrawPrivacyConsentDto) {
    const requestHash = createHash('sha256')
      .update(JSON.stringify({ action: 'PRIVACY_CONSENT_WITHDRAWAL', userId }))
      .digest('hex');
    return this.prisma.$transaction(async (transaction) => {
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
      const user = await transaction.user.findUnique({
        where: { id: userId },
        select: { id: true },
      });
      if (!user) throw new NotFoundException('User account does not exist');
      const withdrawnAt = new Date();
      const withdrawn = await transaction.privacyConsent.updateMany({
        where: { userId, revokedAt: null },
        data: { revokedAt: withdrawnAt },
      });
      await transaction.device.updateMany({
        where: { userId, revokedAt: null },
        data: {
          pushProvider: null,
          pushTokenHash: null,
          pushTokenEncrypted: null,
        },
      });
      await transaction.auditLog.create({
        data: {
          actorUserId: userId,
          action: 'PRIVACY_CONSENT_WITHDRAWN',
          resourceType: 'USER',
          resourceId: userId,
          afterData: { withdrawnAt: withdrawnAt.toISOString(), consentCount: withdrawn.count },
        },
      });
      const response: Prisma.InputJsonObject = {
        withdrawnAt: withdrawnAt.toISOString(),
        consentCount: withdrawn.count,
      };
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

  async requestDeletion(auth: CurrentAuth, input: RequestAccountDeletionDto) {
    const now = new Date();
    const authenticationAge = now.getTime() - auth.authenticatedAt.getTime();
    if (authenticationAge < -60_000 || authenticationAge > 5 * 60 * 1000) {
      throw new UnauthorizedException('Please log in again before deleting the account');
    }
    const requestHash = createHash('sha256')
      .update(JSON.stringify({ action: 'ACCOUNT_DELETION', userId: auth.userId }))
      .digest('hex');
    return this.prisma.$transaction(async (transaction) => {
      const user = await transaction.user.findUnique({ where: { id: auth.userId } });
      if (!user) throw new NotFoundException('User account does not exist');
      const prior = await transaction.idempotencyRequest.findUnique({
        where: { userId_requestId: { userId: auth.userId, requestId: input.requestId } },
        select: { requestHash: true, responseBody: true },
      });
      if (prior) {
        if (prior.requestHash !== requestHash) {
          throw new ConflictException('The requestId was already used for different input');
        }
        return prior.responseBody;
      }
      const creatorMemberships = await transaction.membership.findMany({
        where: {
          userId: auth.userId,
          role: MembershipRole.CREATOR,
          status: MembershipStatus.ACTIVE,
          household: { deletionRequestedAt: null },
        },
        select: { householdId: true },
      });
      if (creatorMemberships.length > 0) {
        throw new ConflictException({
          code: 'HOUSEHOLD_OWNERSHIP_TRANSFER_REQUIRED',
          message: 'Delete or transfer owned households before deleting the account',
          details: { householdIds: creatorMemberships.map((item) => item.householdId) },
        });
      }
      if (user.deletionRequestedAt) {
        throw new ConflictException('Account is already pending deletion');
      }
      const requestedAt = new Date();
      await transaction.user.update({
        where: { id: auth.userId },
        data: { deletionRequestedAt: requestedAt },
      });
      await transaction.membership.updateMany({
        where: { userId: auth.userId, status: MembershipStatus.ACTIVE },
        data: {
          status: MembershipStatus.REVOKED,
          revokedAt: requestedAt,
          version: { increment: 1 },
        },
      });
      await transaction.device.updateMany({
        where: { userId: auth.userId, revokedAt: null },
        data: {
          revokedAt: requestedAt,
          refreshTokenHash: null,
          pushProvider: null,
          pushTokenHash: null,
          pushTokenEncrypted: null,
        },
      });
      await transaction.privacyConsent.updateMany({
        where: { userId: auth.userId, revokedAt: null },
        data: { revokedAt: requestedAt },
      });
      const deletion = await transaction.deletionRequest.create({
        data: {
          requestedByUserId: auth.userId,
          targetType: DeletionTargetType.ACCOUNT,
          targetId: auth.userId,
          executeAfter: new Date(requestedAt.getTime() + 7 * 24 * 60 * 60 * 1000),
        },
      });
      await transaction.auditLog.create({
        data: {
          actorUserId: auth.userId,
          action: 'ACCOUNT_DELETION_REQUESTED',
          resourceType: 'USER',
          resourceId: auth.userId,
          afterData: {
            requestedAt: requestedAt.toISOString(),
            executeAfter: deletion.executeAfter.toISOString(),
          },
        },
      });
      await transaction.outboxEvent.create({
        data: {
          aggregateType: 'USER',
          aggregateId: auth.userId,
          eventType: 'ACCOUNT_DELETION_REQUESTED',
          payload: { userId: auth.userId, deletionRequestId: deletion.id },
        },
      });
      const response: Prisma.InputJsonObject = {
        deletionRequestId: deletion.id,
        requestedAt: requestedAt.toISOString(),
        executeAfter: deletion.executeAfter.toISOString(),
      };
      await transaction.idempotencyRequest.create({
        data: {
          userId: auth.userId,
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
