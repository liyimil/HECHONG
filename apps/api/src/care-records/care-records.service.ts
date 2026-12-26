import { createHash } from 'node:crypto';
import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  CareRecordType,
  CareRecordValidity,
  CareTaskStatus,
  MembershipRole,
  MembershipStatus,
  Prisma,
  PrismaService,
  TaskRiskLevel,
} from '@hepet/database';
import type { CorrectCareRecordDto } from './dto/correct-care-record.dto';
import type { RevokeCareRecordDto } from './dto/revoke-care-record.dto';

const recordManagerRoles: MembershipRole[] = [MembershipRole.CREATOR, MembershipRole.ADMIN];
// Five seconds of UI time plus bounded response and return-trip latency.
const memberUndoWindowMs = 10_000;
const correctableTypes: CareRecordType[] = [CareRecordType.COMPLETION, CareRecordType.CORRECTION];

export interface RecordMutationResponse {
  task: {
    id: string;
    status: CareTaskStatus;
    version: number;
    completedAt: string | null;
  };
  originalRecord: {
    id: string;
    validity: CareRecordValidity;
  };
  appendedRecord: {
    id: string;
    actorUserId: string;
    type: CareRecordType;
    validity: CareRecordValidity;
    replacesRecordId: string;
    performedAt: string;
    reasonCode: string | null;
  };
}

@Injectable()
export class CareRecordsService {
  constructor(private readonly prisma: PrismaService) {}

  async revoke(
    userId: string,
    householdId: string,
    recordId: string,
    input: RevokeCareRecordDto,
  ): Promise<RecordMutationResponse> {
    const requestHash = this.requestHash('REVOKE', householdId, recordId, input);
    return this.prisma.$transaction(async (transaction) => {
      const role = await this.requireRole(transaction, userId, householdId);
      if (!recordManagerRoles.includes(role) && role !== MembershipRole.MEMBER) {
        throw new ForbiddenException('Current role cannot revoke records');
      }
      const prior = await this.findPrior(transaction, userId, input.requestId, requestHash);
      if (prior) return prior;
      const original = await transaction.careRecord.findFirst({
        where: { id: recordId, task: { householdId } },
        include: { task: true },
      });
      if (!original) throw new NotFoundException('Care record does not exist');
      if (role === MembershipRole.MEMBER) {
        const age = Date.now() - original.createdAt.getTime();
        if (
          original.actorUserId !== userId ||
          original.type !== CareRecordType.COMPLETION ||
          original.task.riskLevel === TaskRiskLevel.HIGH ||
          original.source !== 'APP' ||
          input.reasonCode !== 'NOT_PERFORMED' ||
          age < 0 ||
          age > memberUndoWindowMs
        ) {
          throw new ForbiddenException({
            code: 'QUICK_UNDO_NOT_ALLOWED',
            message: '请联系家庭管理员核实并撤销记录。',
          });
        }
      }
      if (!correctableTypes.includes(original.type)) {
        throw new ConflictException({
          code: 'RECORD_NOT_REVOCABLE',
          message: 'Only a primary completion fact can reopen a task',
        });
      }

      const recordUpdate = await transaction.careRecord.updateMany({
        where: {
          id: recordId,
          validity: CareRecordValidity.VALID,
          type: { in: correctableTypes },
        },
        data: { validity: CareRecordValidity.REVOKED },
      });
      if (recordUpdate.count !== 1) {
        const raced = await this.findPrior(transaction, userId, input.requestId, requestHash);
        if (raced) return raced;
        throw new ConflictException({
          code: 'RECORD_NOT_VALID',
          message: 'Only a currently valid record can be revoked',
        });
      }
      const now = new Date();
      const nextStatus = this.openStatus(original.task, now);
      const taskUpdate = await transaction.careTask.updateMany({
        where: { id: original.taskId, version: input.expectedTaskVersion },
        data: {
          status: nextStatus,
          completedAt: null,
          version: { increment: 1 },
        },
      });
      if (taskUpdate.count !== 1) {
        throw new ConflictException({
          code: 'TASK_VERSION_CONFLICT',
          message: 'Task state changed; refresh before retrying',
        });
      }
      const appended = await transaction.careRecord.create({
        data: {
          taskId: original.taskId,
          actorUserId: userId,
          type: CareRecordType.REVOCATION,
          performedAt: now,
          source: 'APP',
          reasonCode: input.reasonCode,
          replacesRecordId: original.id,
        },
      });
      const task = await transaction.careTask.findUniqueOrThrow({ where: { id: original.taskId } });
      const response = this.response(task, original.id, CareRecordValidity.REVOKED, appended);
      await this.finalize(transaction, {
        userId,
        householdId,
        taskId: task.id,
        taskVersion: task.version,
        recordId: appended.id,
        action: 'CARE_RECORD_REVOKED',
        requestId: input.requestId,
        requestHash,
        response,
      });
      return response;
    });
  }

  async correct(
    userId: string,
    householdId: string,
    recordId: string,
    input: CorrectCareRecordDto,
  ): Promise<RecordMutationResponse> {
    const correctedAt = new Date(input.performedAt);
    const requestHash = this.requestHash('CORRECT', householdId, recordId, input);
    return this.prisma.$transaction(async (transaction) => {
      const role = await this.requireRole(transaction, userId, householdId);
      if (!recordManagerRoles.includes(role)) {
        throw new ForbiddenException('Current role cannot correct records');
      }
      const prior = await this.findPrior(transaction, userId, input.requestId, requestHash);
      if (prior) return prior;
      if (correctedAt.getTime() > Date.now()) {
        throw new BadRequestException({
          code: 'CARE_RECORD_TIME_IN_FUTURE',
          message: 'Corrected care record time cannot be in the future',
        });
      }
      const original = await transaction.careRecord.findFirst({
        where: { id: recordId, task: { householdId } },
        include: { task: true },
      });
      if (!original) throw new NotFoundException('Care record does not exist');
      if (!correctableTypes.includes(original.type)) {
        throw new ConflictException({
          code: 'RECORD_NOT_CORRECTABLE',
          message: 'Only a completion fact can be corrected',
        });
      }
      const correctedActorUserId = await this.correctedActorUserId(
        transaction,
        householdId,
        original.actorUserId,
        input,
      );

      const recordUpdate = await transaction.careRecord.updateMany({
        where: {
          id: recordId,
          validity: CareRecordValidity.VALID,
          type: { in: correctableTypes },
        },
        data: { validity: CareRecordValidity.SUPERSEDED },
      });
      if (recordUpdate.count !== 1) {
        const racedRequest = await this.findPrior(
          transaction,
          userId,
          input.requestId,
          requestHash,
        );
        if (racedRequest) return racedRequest;
        throw new ConflictException({
          code: 'RECORD_NOT_VALID',
          message: 'Only a currently valid record can be corrected',
        });
      }
      const taskUpdate = await transaction.careTask.updateMany({
        where: { id: original.taskId, version: input.expectedTaskVersion },
        data: {
          status: CareTaskStatus.COMPLETED,
          completedAt: correctedAt,
          version: { increment: 1 },
        },
      });
      if (taskUpdate.count !== 1) {
        throw new ConflictException({
          code: 'TASK_VERSION_CONFLICT',
          message: 'Task state changed; refresh before retrying',
        });
      }
      const appended = await transaction.careRecord.create({
        data: {
          taskId: original.taskId,
          actorUserId: correctedActorUserId,
          type: CareRecordType.CORRECTION,
          performedAt: correctedAt,
          source: input.source,
          reasonCode: input.reasonCode,
          replacesRecordId: original.id,
        },
      });
      const task = await transaction.careTask.findUniqueOrThrow({ where: { id: original.taskId } });
      const response = this.response(task, original.id, CareRecordValidity.SUPERSEDED, appended);
      await this.finalize(transaction, {
        userId,
        householdId,
        taskId: task.id,
        taskVersion: task.version,
        recordId: appended.id,
        action: 'CARE_RECORD_CORRECTED',
        requestId: input.requestId,
        requestHash,
        response,
      });
      return response;
    });
  }

  private async requireRole(
    transaction: Prisma.TransactionClient,
    userId: string,
    householdId: string,
  ): Promise<MembershipRole> {
    const membership = await transaction.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { role: true },
    });
    if (!membership) throw new NotFoundException('Household does not exist or is not visible');
    return membership.role;
  }

  private openStatus(
    task: { scheduledStartAt: Date; scheduledEndAt: Date },
    now: Date,
  ): CareTaskStatus {
    if (now < task.scheduledStartAt) return CareTaskStatus.SCHEDULED;
    if (now <= task.scheduledEndAt) return CareTaskStatus.ACTIVE;
    return CareTaskStatus.OVERDUE;
  }

  private async correctedActorUserId(
    transaction: Prisma.TransactionClient,
    householdId: string,
    originalActorUserId: string,
    input: CorrectCareRecordDto,
  ): Promise<string> {
    if (input.reasonCode !== 'WRONG_ACTOR') return originalActorUserId;
    if (!input.performedByUserId) {
      throw new BadRequestException({
        code: 'CORRECTED_ACTOR_REQUIRED',
        message: 'A corrected executor is required for WRONG_ACTOR',
      });
    }
    const membership = await transaction.membership.findFirst({
      where: {
        householdId,
        userId: input.performedByUserId,
        status: MembershipStatus.ACTIVE,
      },
      select: { id: true },
    });
    if (!membership) {
      throw new NotFoundException({
        code: 'CORRECTED_ACTOR_NOT_ACTIVE',
        message: 'Corrected executor is not an active household member',
      });
    }
    return input.performedByUserId;
  }

  private async findPrior(
    transaction: Prisma.TransactionClient,
    userId: string,
    requestId: string,
    requestHash: string,
  ): Promise<RecordMutationResponse | null> {
    const prior = await transaction.idempotencyRequest.findUnique({
      where: { userId_requestId: { userId, requestId } },
      select: { requestHash: true, responseBody: true },
    });
    if (!prior) return null;
    if (prior.requestHash !== requestHash) {
      throw new ConflictException('The requestId was already used for different input');
    }
    return prior.responseBody as unknown as RecordMutationResponse;
  }

  private requestHash(
    action: string,
    householdId: string,
    recordId: string,
    input: object,
  ): string {
    const values = Object.entries(input).sort(([left], [right]) => left.localeCompare(right));
    return createHash('sha256')
      .update(JSON.stringify({ action, householdId, recordId, input: Object.fromEntries(values) }))
      .digest('hex');
  }

  private response(
    task: {
      id: string;
      status: CareTaskStatus;
      version: number;
      completedAt: Date | null;
    },
    originalRecordId: string,
    originalValidity: CareRecordValidity,
    appended: {
      id: string;
      actorUserId: string;
      type: CareRecordType;
      validity: CareRecordValidity;
      replacesRecordId: string | null;
      performedAt: Date;
      reasonCode: string | null;
    },
  ): RecordMutationResponse {
    if (!appended.replacesRecordId)
      throw new Error('Appended audit record must reference its source');
    return {
      task: {
        id: task.id,
        status: task.status,
        version: task.version,
        completedAt: task.completedAt?.toISOString() ?? null,
      },
      originalRecord: { id: originalRecordId, validity: originalValidity },
      appendedRecord: {
        id: appended.id,
        actorUserId: appended.actorUserId,
        type: appended.type,
        validity: appended.validity,
        replacesRecordId: appended.replacesRecordId,
        performedAt: appended.performedAt.toISOString(),
        reasonCode: appended.reasonCode,
      },
    };
  }

  private async finalize(
    transaction: Prisma.TransactionClient,
    input: {
      userId: string;
      householdId: string;
      taskId: string;
      taskVersion: number;
      recordId: string;
      action: string;
      requestId: string;
      requestHash: string;
      response: RecordMutationResponse;
    },
  ): Promise<void> {
    const household = await transaction.household.update({
      where: { id: input.householdId },
      data: { changeSeq: { increment: 1 } },
      select: { changeSeq: true },
    });
    await transaction.changeEvent.create({
      data: {
        householdId: input.householdId,
        seq: household.changeSeq,
        resourceType: 'CARE_TASK',
        resourceId: input.taskId,
        resourceVer: input.taskVersion,
        changeType: input.action.replace('CARE_RECORD_', ''),
      },
    });
    await transaction.auditLog.create({
      data: {
        householdId: input.householdId,
        actorUserId: input.userId,
        action: input.action,
        resourceType: 'CARE_RECORD',
        resourceId: input.recordId,
        afterData: input.response as unknown as Prisma.InputJsonObject,
      },
    });
    await transaction.outboxEvent.create({
      data: {
        aggregateType: 'CARE_TASK',
        aggregateId: input.taskId,
        eventType: input.action,
        payload: {
          householdId: input.householdId,
          taskId: input.taskId,
          recordId: input.recordId,
          changeSequence: household.changeSeq.toString(),
        },
      },
    });
    await transaction.idempotencyRequest.create({
      data: {
        userId: input.userId,
        requestId: input.requestId,
        requestHash: input.requestHash,
        responseCode: 200,
        responseBody: input.response as unknown as Prisma.InputJsonObject,
        expiresAt: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
      },
    });
  }
}
