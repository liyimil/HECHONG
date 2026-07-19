import { createHash } from 'node:crypto';
import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { MembershipRole, MembershipStatus, Prisma, PrismaService } from '@hepet/database';
import type { CreateMedicationDto } from './dto/create-medication.dto';
import type { CreateMedicationVersionDto } from './dto/create-medication-version.dto';
import { EntitlementsService } from '../entitlements/entitlements.service';

const medicationManagerRoles: MembershipRole[] = [MembershipRole.CREATOR, MembershipRole.ADMIN];

export interface MedicationResponse {
  id: string;
  householdId: string;
  petId: string;
  name: string;
  version: number;
  currentVersion: {
    id: string;
    version: number;
    doseValue: string;
    doseUnit: string;
    administrationRoute: string;
    effectiveFrom: string;
  };
}

@Injectable()
export class MedicationsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly entitlements: EntitlementsService,
  ) {}

  async list(userId: string, householdId: string, petId: string) {
    await this.requireMembership(this.prisma, userId, householdId);
    return this.prisma.medication.findMany({
      where: { householdId, petId, archivedAt: null },
      orderBy: { createdAt: 'asc' },
      include: { versions: { orderBy: { version: 'desc' } } },
    });
  }

  async create(
    userId: string,
    householdId: string,
    input: CreateMedicationDto,
  ): Promise<MedicationResponse> {
    const requestHash = this.requestHash('CREATE', householdId, input);
    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId, medicationManagerRoles);
      const prior = await this.findPrior(transaction, userId, input.requestId, requestHash);
      if (prior) return prior;
      const pet = await transaction.pet.findFirst({
        where: { id: input.petId, householdId, deletedAt: null },
        select: { id: true },
      });
      if (!pet) throw new NotFoundException('Pet does not exist in this household');
      await this.entitlements.assertCanAddMedication(transaction, householdId, pet.id);
      const effectiveFrom = input.effectiveFrom ? new Date(input.effectiveFrom) : new Date();
      const medication = await transaction.medication.create({
        data: {
          householdId,
          petId: pet.id,
          name: input.name.trim(),
          versions: {
            create: {
              version: 1,
              doseValue: new Prisma.Decimal(input.doseValue),
              doseUnit: input.doseUnit,
              administrationRoute: input.administrationRoute,
              effectiveFrom,
              createdByUserId: userId,
            },
          },
        },
        include: { versions: true },
      });
      const current = medication.versions[0];
      if (!current) throw new Error('Medication must have its initial version');
      return this.finalize(
        transaction,
        userId,
        medication,
        current,
        'MEDICATION_CREATED',
        requestHash,
        input.requestId,
      );
    });
  }

  async createVersion(
    userId: string,
    householdId: string,
    medicationId: string,
    input: CreateMedicationVersionDto,
  ): Promise<MedicationResponse> {
    const requestHash = this.requestHash('CREATE_VERSION', medicationId, input);
    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId, medicationManagerRoles);
      const prior = await this.findPrior(transaction, userId, input.requestId, requestHash);
      if (prior) return prior;
      const medication = await transaction.medication.findFirst({
        where: { id: medicationId, householdId, archivedAt: null },
        include: { versions: { orderBy: { version: 'desc' }, take: 1 } },
      });
      if (!medication) throw new NotFoundException('Medication does not exist');
      const previous = medication.versions[0];
      if (!previous) throw new Error('Medication has no active version');
      const effectiveFrom = input.effectiveFrom ? new Date(input.effectiveFrom) : new Date();
      if (effectiveFrom <= previous.effectiveFrom) {
        throw new ConflictException('New medication version must start after the prior version');
      }
      const changed = await transaction.medication.updateMany({
        where: { id: medicationId, householdId, version: input.expectedVersion },
        data: {
          ...(input.name !== undefined ? { name: input.name.trim() } : {}),
          version: { increment: 1 },
        },
      });
      if (changed.count !== 1) {
        throw new ConflictException({
          code: 'MEDICATION_VERSION_CONFLICT',
          message: 'Medication changed; refresh before retrying',
        });
      }
      await transaction.medicationVersion.update({
        where: { id: previous.id },
        data: { effectiveTo: effectiveFrom },
      });
      const current = await transaction.medicationVersion.create({
        data: {
          medicationId,
          version: previous.version + 1,
          doseValue: new Prisma.Decimal(input.doseValue),
          doseUnit: input.doseUnit,
          administrationRoute: input.administrationRoute,
          effectiveFrom,
          createdByUserId: userId,
        },
      });
      const updated = await transaction.medication.findUniqueOrThrow({
        where: { id: medicationId },
      });
      return this.finalize(
        transaction,
        userId,
        updated,
        current,
        'MEDICATION_VERSION_CREATED',
        requestHash,
        input.requestId,
      );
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
    if (!membership) throw new NotFoundException('Household does not exist or is not visible');
    if (allowedRoles && !allowedRoles.includes(membership.role)) {
      throw new ForbiddenException('Current role cannot manage medications');
    }
  }

  private async finalize(
    transaction: Prisma.TransactionClient,
    userId: string,
    medication: {
      id: string;
      householdId: string;
      petId: string;
      name: string;
      version: number;
    },
    current: {
      id: string;
      version: number;
      doseValue: Prisma.Decimal;
      doseUnit: string;
      administrationRoute: string;
      effectiveFrom: Date;
    },
    action: string,
    requestHash: string,
    requestId: string,
  ): Promise<MedicationResponse> {
    const response: MedicationResponse = {
      id: medication.id,
      householdId: medication.householdId,
      petId: medication.petId,
      name: medication.name,
      version: medication.version,
      currentVersion: {
        id: current.id,
        version: current.version,
        doseValue: current.doseValue.toString(),
        doseUnit: current.doseUnit,
        administrationRoute: current.administrationRoute,
        effectiveFrom: current.effectiveFrom.toISOString(),
      },
    };
    const household = await transaction.household.update({
      where: { id: medication.householdId },
      data: { changeSeq: { increment: 1 } },
      select: { changeSeq: true },
    });
    await transaction.changeEvent.create({
      data: {
        householdId: medication.householdId,
        seq: household.changeSeq,
        resourceType: 'MEDICATION',
        resourceId: medication.id,
        resourceVer: medication.version,
        changeType: action.replace('MEDICATION_', ''),
      },
    });
    await transaction.auditLog.create({
      data: {
        householdId: medication.householdId,
        actorUserId: userId,
        action,
        resourceType: 'MEDICATION',
        resourceId: medication.id,
        afterData: response as unknown as Prisma.InputJsonObject,
      },
    });
    await transaction.outboxEvent.create({
      data: {
        aggregateType: 'MEDICATION',
        aggregateId: medication.id,
        eventType: action,
        payload: {
          householdId: medication.householdId,
          medicationId: medication.id,
          changeSequence: household.changeSeq.toString(),
        },
      },
    });
    await transaction.idempotencyRequest.create({
      data: {
        userId,
        requestId,
        requestHash,
        responseCode: 200,
        responseBody: response as unknown as Prisma.InputJsonObject,
        expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
      },
    });
    return response;
  }

  private requestHash(action: string, scope: string, input: object): string {
    return createHash('sha256')
      .update(
        JSON.stringify({ action, scope, input: Object.fromEntries(Object.entries(input).sort()) }),
      )
      .digest('hex');
  }

  private async findPrior(
    transaction: Prisma.TransactionClient,
    userId: string,
    requestId: string,
    requestHash: string,
  ): Promise<MedicationResponse | null> {
    const prior = await transaction.idempotencyRequest.findUnique({
      where: { userId_requestId: { userId, requestId } },
      select: { requestHash: true, responseBody: true },
    });
    if (!prior) return null;
    if (prior.requestHash !== requestHash) {
      throw new ConflictException('The requestId was already used for different input');
    }
    return prior.responseBody as unknown as MedicationResponse;
  }
}
