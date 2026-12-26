import { createHash } from 'node:crypto';
import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  MembershipRole,
  MembershipStatus,
  PetSpecies,
  Prisma,
  PrismaService,
} from '@hepet/database';
import type { CreatePetDto } from './dto/create-pet.dto';
import type { UpdatePetDto } from './dto/update-pet.dto';
import type { DeletePetDto } from './dto/delete-pet.dto';
import { EntitlementsService } from '../entitlements/entitlements.service';

const petManagerRoles: MembershipRole[] = [MembershipRole.CREATOR, MembershipRole.ADMIN];

@Injectable()
export class PetsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly entitlements: EntitlementsService,
  ) {}

  async create(userId: string, householdId: string, input: CreatePetDto) {
    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId, petManagerRoles);
      await this.entitlements.assertCanAddPet(transaction, householdId);
      const pet = await transaction.pet.create({
        data: {
          householdId,
          name: input.name.trim(),
          species: input.species === 'CAT' ? PetSpecies.CAT : PetSpecies.DOG,
          ...(input.birthDate ? { birthDate: new Date(`${input.birthDate}T00:00:00.000Z`) } : {}),
          ...(input.weightGrams ? { weightGrams: input.weightGrams } : {}),
        },
        select: {
          id: true,
          householdId: true,
          name: true,
          species: true,
          birthDate: true,
          weightGrams: true,
          version: true,
          createdAt: true,
        },
      });
      const sequence = await this.nextHouseholdSequence(transaction, householdId);
      await transaction.changeEvent.create({
        data: {
          householdId,
          seq: sequence,
          resourceType: 'PET',
          resourceId: pet.id,
          resourceVer: pet.version,
          changeType: 'CREATED',
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId,
          actorUserId: userId,
          action: 'PET_CREATED',
          resourceType: 'PET',
          resourceId: pet.id,
          afterData: this.petAuditData(pet),
        },
      });
      return pet;
    });
  }

  async list(userId: string, householdId: string) {
    await this.requireMembership(this.prisma, userId, householdId);
    return this.prisma.pet.findMany({
      where: { householdId, deletedAt: null },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true,
        householdId: true,
        name: true,
        species: true,
        birthDate: true,
        weightGrams: true,
        avatarUrl: true,
        version: true,
        createdAt: true,
        updatedAt: true,
      },
    });
  }

  async update(userId: string, householdId: string, petId: string, input: UpdatePetDto) {
    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId, petManagerRoles);
      const before = await transaction.pet.findFirst({
        where: { id: petId, householdId, deletedAt: null },
      });
      if (!before) {
        throw new NotFoundException('宠物不存在');
      }

      const updated = await transaction.pet.updateMany({
        where: { id: petId, householdId, deletedAt: null, version: input.expectedVersion },
        data: {
          ...(input.name !== undefined ? { name: input.name.trim() } : {}),
          ...(input.species !== undefined
            ? { species: input.species === 'CAT' ? PetSpecies.CAT : PetSpecies.DOG }
            : {}),
          ...(input.birthDate !== undefined
            ? { birthDate: new Date(`${input.birthDate}T00:00:00.000Z`) }
            : {}),
          ...(input.weightGrams !== undefined ? { weightGrams: input.weightGrams } : {}),
          version: { increment: 1 },
        },
      });
      if (updated.count !== 1) {
        throw new ConflictException('宠物资料已被其他成员修改，请刷新后重试');
      }

      const pet = await transaction.pet.findUniqueOrThrow({ where: { id: petId } });
      const sequence = await this.nextHouseholdSequence(transaction, householdId);
      await transaction.changeEvent.create({
        data: {
          householdId,
          seq: sequence,
          resourceType: 'PET',
          resourceId: pet.id,
          resourceVer: pet.version,
          changeType: 'UPDATED',
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId,
          actorUserId: userId,
          action: 'PET_UPDATED',
          resourceType: 'PET',
          resourceId: pet.id,
          beforeData: this.petAuditData(before),
          afterData: this.petAuditData(pet),
        },
      });
      return pet;
    });
  }

  async delete(userId: string, householdId: string, petId: string, input: DeletePetDto) {
    const requestHash = createHash('sha256')
      .update(JSON.stringify({ householdId, petId, expectedVersion: input.expectedVersion }))
      .digest('hex');
    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId, petManagerRoles);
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
      const before = await transaction.pet.findFirst({
        where: { id: petId, householdId, deletedAt: null },
      });
      if (!before) throw new NotFoundException('Pet does not exist');
      if (input.confirmationName !== before.name) {
        throw new ConflictException('Pet name confirmation does not match');
      }
      const deletedAt = new Date();
      const changed = await transaction.pet.updateMany({
        where: { id: petId, householdId, deletedAt: null, version: input.expectedVersion },
        data: { deletedAt, version: { increment: 1 } },
      });
      if (changed.count !== 1) {
        throw new ConflictException('Pet changed; refresh before retrying deletion');
      }
      await transaction.carePlan.updateMany({
        where: { petId, householdId, pausedAt: null },
        data: { pausedAt: deletedAt, version: { increment: 1 } },
      });
      await transaction.careTask.updateMany({
        where: {
          petId,
          householdId,
          status: { in: ['SCHEDULED', 'ACTIVE', 'OVERDUE'] },
        },
        data: { status: 'CANCELED', version: { increment: 1 } },
      });
      await transaction.notification.updateMany({
        where: { petId, householdId, status: { in: ['SCHEDULED', 'CLAIMED'] } },
        data: { status: 'CANCELED', canceledAt: deletedAt, claimId: null },
      });
      await transaction.attachment.updateMany({
        where: { petId, householdId, status: { not: 'DELETED' } },
        data: { status: 'DELETED', deletedAt },
      });
      const pet = await transaction.pet.findUniqueOrThrow({ where: { id: petId } });
      const sequence = await this.nextHouseholdSequence(transaction, householdId);
      await transaction.changeEvent.create({
        data: {
          householdId,
          seq: sequence,
          resourceType: 'PET',
          resourceId: petId,
          resourceVer: pet.version,
          changeType: 'DELETED',
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId,
          actorUserId: userId,
          action: 'PET_DELETED',
          resourceType: 'PET',
          resourceId: petId,
          beforeData: this.petAuditData(before),
          afterData: { deletedAt: deletedAt.toISOString(), version: pet.version },
        },
      });
      await transaction.outboxEvent.create({
        data: {
          aggregateType: 'PET',
          aggregateId: petId,
          eventType: 'PET_DELETED',
          payload: { householdId, petId, changeSequence: sequence.toString() },
        },
      });
      const response: Prisma.InputJsonObject = {
        id: petId,
        deletedAt: deletedAt.toISOString(),
        historyPreserved: true,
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

  private async requireMembership(
    database: Prisma.TransactionClient | PrismaService,
    userId: string,
    householdId: string,
    allowedRoles?: MembershipRole[],
  ): Promise<void> {
    const membership = await database.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { role: true },
    });
    if (!membership) {
      throw new NotFoundException('家庭不存在或无权访问');
    }
    if (allowedRoles && !allowedRoles.includes(membership.role)) {
      throw new ForbiddenException('当前角色无权管理宠物资料');
    }
  }

  private async nextHouseholdSequence(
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

  private petAuditData(pet: {
    name: string;
    species: PetSpecies;
    birthDate: Date | null;
    weightGrams: number | null;
    version: number;
  }): Prisma.InputJsonObject {
    return {
      name: pet.name,
      species: pet.species,
      birthDate: pet.birthDate?.toISOString() ?? null,
      weightGrams: pet.weightGrams,
      version: pet.version,
    };
  }
}
