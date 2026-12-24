import { createHash, randomUUID } from 'node:crypto';
import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  GoneException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { MembershipRole, MembershipStatus, Prisma, PrismaService } from '@hepet/database';
import { parseEnvironment } from '../config/environment';
import type { AcceptInvitationDto } from './dto/accept-invitation.dto';
import type { CreateInvitationDto } from './dto/create-invitation.dto';
import type { PreviewInvitationDto } from './dto/preview-invitation.dto';
import { invitationCredentials, invitationDigest } from './invitation.crypto';
import { EntitlementsService } from '../entitlements/entitlements.service';

type JsonResponse = Prisma.InputJsonObject;
const invitationManagerRoles: MembershipRole[] = [MembershipRole.CREATOR, MembershipRole.ADMIN];

@Injectable()
export class InvitationsService {
  private readonly secret = parseEnvironment().INVITATION_TOKEN_SECRET;

  constructor(
    private readonly prisma: PrismaService,
    private readonly entitlements: EntitlementsService,
  ) {}

  async list(userId: string, householdId: string) {
    await this.requireManager(this.prisma, userId, householdId);
    return this.prisma.invitation.findMany({
      where: {
        householdId,
        revokedAt: null,
        expiresAt: { gt: new Date() },
        usedCount: { lt: this.prisma.invitation.fields.maxUses },
      },
      select: {
        id: true,
        role: true,
        createdAt: true,
        expiresAt: true,
        usedCount: true,
        maxUses: true,
        createdBy: { select: { nickname: true } },
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    });
  }

  async create(
    userId: string,
    householdId: string,
    input: CreateInvitationDto,
  ): Promise<JsonResponse> {
    const requestHash = this.requestHash('CREATE', householdId, input);
    return this.prisma.$transaction(async (transaction) => {
      const actor = await this.requireManager(transaction, userId, householdId);
      const prior = await this.findPrior<JsonResponse>(
        transaction,
        userId,
        input.requestId,
        requestHash,
      );
      if (prior) {
        const { nonce, ...metadata } = prior;
        if (typeof nonce !== 'string') throw new GoneException('Please create a new invitation');
        return { ...metadata, ...invitationCredentials(this.secret, nonce) };
      }

      if (input.role === 'ADMIN' && actor.role !== MembershipRole.CREATOR) {
        throw new ForbiddenException('Only the household creator can invite an administrator');
      }
      const expiresAt = new Date(Date.now() + (input.expiresInHours ?? 24) * 60 * 60 * 1000);
      let nonce = randomUUID();
      let credentials = invitationCredentials(this.secret, nonce);
      for (let attempt = 0; attempt < 8; attempt++) {
        const existing = await transaction.invitation.findUnique({
          where: { codeHash: invitationDigest(this.secret, credentials.code) },
          select: { id: true },
        });
        if (!existing) break;
        if (attempt === 7) throw new ConflictException('Please retry invitation creation');
        nonce = randomUUID();
        credentials = invitationCredentials(this.secret, nonce);
      }
      const invitation = await transaction.invitation.create({
        data: {
          householdId,
          createdByUserId: userId,
          role: MembershipRole[input.role],
          tokenHash: invitationDigest(this.secret, credentials.token),
          codeHash: invitationDigest(this.secret, credentials.code),
          expiresAt,
          maxUses: input.maxUses ?? 1,
        },
      });
      const sequence = await this.nextSequence(transaction, householdId);
      await this.writeChange(transaction, {
        userId,
        householdId,
        sequence,
        resourceId: invitation.id,
        version: 1,
        action: 'INVITATION_CREATED',
        data: {
          role: invitation.role,
          expiresAt: invitation.expiresAt.toISOString(),
          maxUses: invitation.maxUses,
        },
      });
      const response: JsonResponse = {
        id: invitation.id,
        role: invitation.role,
        expiresAt: invitation.expiresAt.toISOString(),
        maxUses: invitation.maxUses,
      };
      await this.savePrior(transaction, userId, input.requestId, requestHash, {
        ...response,
        nonce,
      });
      return { ...response, ...credentials };
    });
  }

  async preview(input: PreviewInvitationDto) {
    const invitation = await this.findActiveInvitation(this.prisma, input);
    return {
      household: {
        id: invitation.household.id,
        name: invitation.household.name,
      },
      pets: invitation.household.pets.map((pet) => ({
        id: pet.id,
        name: pet.name,
        species: pet.species,
        avatarUrl: pet.avatarUrl,
      })),
      role: invitation.role,
      expiresAt: invitation.expiresAt,
    };
  }

  async accept(userId: string, input: AcceptInvitationDto) {
    const lookupHash = this.lookupHash(input);
    const requestHash = this.requestHash('ACCEPT', lookupHash, input);
    return this.prisma.$transaction(async (transaction) => {
      const prior = await this.findPrior<JsonResponse>(
        transaction,
        userId,
        input.requestId,
        requestHash,
      );
      if (prior) return prior;

      const invitation = await this.findActiveInvitation(transaction, input);
      const existing = await transaction.membership.findUnique({
        where: { userId_householdId: { userId, householdId: invitation.householdId } },
      });
      if (existing?.status === MembershipStatus.ACTIVE) {
        const response: JsonResponse = {
          householdId: invitation.householdId,
          membershipId: existing.id,
          role: existing.role,
          alreadyMember: true,
        };
        await this.savePrior(transaction, userId, input.requestId, requestHash, response);
        return response;
      }

      await this.entitlements.assertCanAddMember(transaction, invitation.householdId);

      const consumed = await transaction.invitation.updateMany({
        where: {
          id: invitation.id,
          revokedAt: null,
          expiresAt: { gt: new Date() },
          usedCount: { lt: invitation.maxUses },
        },
        data: { usedCount: { increment: 1 } },
      });
      if (consumed.count !== 1) {
        throw new GoneException('Invitation has expired or reached its usage limit');
      }
      const membership = await transaction.membership.upsert({
        where: { userId_householdId: { userId, householdId: invitation.householdId } },
        create: {
          userId,
          householdId: invitation.householdId,
          role: invitation.role,
        },
        update: {
          role: invitation.role,
          status: MembershipStatus.ACTIVE,
          revokedAt: null,
          joinedAt: new Date(),
          version: { increment: 1 },
        },
      });
      const sequence = await this.nextSequence(transaction, invitation.householdId);
      await this.writeChange(transaction, {
        userId,
        householdId: invitation.householdId,
        sequence,
        resourceId: membership.id,
        version: membership.version,
        action: 'MEMBERSHIP_JOINED',
        data: { role: membership.role },
      });
      const response: JsonResponse = {
        householdId: invitation.householdId,
        membershipId: membership.id,
        role: membership.role,
        alreadyMember: false,
      };
      await this.savePrior(transaction, userId, input.requestId, requestHash, response);
      return response;
    });
  }

  async revoke(userId: string, householdId: string, invitationId: string, requestId: string) {
    const requestHash = this.requestHash('REVOKE', householdId, { invitationId });
    return this.prisma.$transaction(async (transaction) => {
      await this.requireManager(transaction, userId, householdId);
      const prior = await this.findPrior<JsonResponse>(transaction, userId, requestId, requestHash);
      if (prior) return prior;
      const revokedAt = new Date();
      const changed = await transaction.invitation.updateMany({
        where: { id: invitationId, householdId, revokedAt: null },
        data: { revokedAt },
      });
      if (changed.count === 0) {
        const existing = await transaction.invitation.findFirst({
          where: { id: invitationId, householdId },
          select: { revokedAt: true },
        });
        if (!existing?.revokedAt) throw new NotFoundException('Invitation does not exist');
        const replay = await this.findPrior<JsonResponse>(
          transaction,
          userId,
          requestId,
          requestHash,
        );
        if (replay) return replay;
        const result = { id: invitationId, revokedAt: existing.revokedAt.toISOString() };
        await this.savePrior(transaction, userId, requestId, requestHash, result);
        return result;
      }
      const sequence = await this.nextSequence(transaction, householdId);
      await this.writeChange(transaction, {
        userId,
        householdId,
        sequence,
        resourceId: invitationId,
        version: 1,
        action: 'INVITATION_REVOKED',
        data: { revokedAt: revokedAt.toISOString() },
      });
      const response: JsonResponse = { id: invitationId, revokedAt: revokedAt.toISOString() };
      await this.savePrior(transaction, userId, requestId, requestHash, response);
      return response;
    });
  }

  private async findActiveInvitation(
    database: Prisma.TransactionClient | PrismaService,
    input: { token?: string; code?: string },
  ) {
    const digest = this.lookupHash(input);
    const invitation = await database.invitation.findFirst({
      where: input.token ? { tokenHash: digest } : { codeHash: digest },
      include: {
        household: {
          select: {
            id: true,
            name: true,
            pets: {
              where: { deletedAt: null },
              orderBy: { createdAt: 'asc' },
              select: { id: true, name: true, species: true, avatarUrl: true },
            },
          },
        },
      },
    });
    if (!invitation) throw new NotFoundException('Invitation does not exist');
    if (
      invitation.revokedAt ||
      invitation.expiresAt <= new Date() ||
      invitation.usedCount >= invitation.maxUses
    ) {
      throw new GoneException('Invitation has expired or reached its usage limit');
    }
    return invitation;
  }

  private lookupHash(input: { token?: string; code?: string }): string {
    if ((!input.token && !input.code) || (input.token && input.code)) {
      throw new BadRequestException('Provide exactly one invitation token or family code');
    }
    return invitationDigest(this.secret, input.token ?? input.code ?? '');
  }

  private async requireManager(
    transaction: Prisma.TransactionClient,
    userId: string,
    householdId: string,
  ) {
    const membership = await transaction.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { role: true },
    });
    if (!membership) throw new NotFoundException('Household does not exist or is not visible');
    if (!invitationManagerRoles.includes(membership.role)) {
      throw new ForbiddenException('Current role cannot manage invitations');
    }
    return membership;
  }

  private async nextSequence(
    transaction: Prisma.TransactionClient,
    householdId: string,
  ): Promise<bigint> {
    const household = await transaction.household.update({
      where: { id: householdId },
      data: { changeSeq: { increment: 1 } },
      select: { changeSeq: true },
    });
    return household.changeSeq;
  }

  private async writeChange(
    transaction: Prisma.TransactionClient,
    input: {
      userId: string;
      householdId: string;
      sequence: bigint;
      resourceId: string;
      version: number;
      action: string;
      data: Prisma.InputJsonObject;
    },
  ): Promise<void> {
    const resourceType = input.action.startsWith('INVITATION') ? 'INVITATION' : 'MEMBERSHIP';
    await transaction.changeEvent.create({
      data: {
        householdId: input.householdId,
        seq: input.sequence,
        resourceType,
        resourceId: input.resourceId,
        resourceVer: input.version,
        changeType: input.action.replace(`${resourceType}_`, ''),
      },
    });
    await transaction.auditLog.create({
      data: {
        householdId: input.householdId,
        actorUserId: input.userId,
        action: input.action,
        resourceType,
        resourceId: input.resourceId,
        afterData: input.data,
      },
    });
    await transaction.outboxEvent.create({
      data: {
        aggregateType: resourceType,
        aggregateId: input.resourceId,
        eventType: input.action,
        payload: {
          householdId: input.householdId,
          resourceId: input.resourceId,
          changeSequence: input.sequence.toString(),
        },
      },
    });
  }

  private requestHash(action: string, scope: string, input: object): string {
    return createHash('sha256')
      .update(
        JSON.stringify({ action, scope, input: Object.fromEntries(Object.entries(input).sort()) }),
      )
      .digest('hex');
  }

  private async findPrior<T>(
    transaction: Prisma.TransactionClient,
    userId: string,
    requestId: string,
    requestHash: string,
  ): Promise<T | null> {
    const prior = await transaction.idempotencyRequest.findUnique({
      where: { userId_requestId: { userId, requestId } },
      select: { requestHash: true, responseBody: true },
    });
    if (!prior) return null;
    if (prior.requestHash !== requestHash) {
      throw new ConflictException('The requestId was already used for different input');
    }
    return prior.responseBody as unknown as T;
  }

  private async savePrior(
    transaction: Prisma.TransactionClient,
    userId: string,
    requestId: string,
    requestHash: string,
    responseBody: JsonResponse,
  ): Promise<void> {
    await transaction.idempotencyRequest.create({
      data: {
        userId,
        requestId,
        requestHash,
        responseCode: 200,
        responseBody,
        expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
      },
    });
  }
}
