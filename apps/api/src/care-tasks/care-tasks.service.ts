import { createHash } from 'node:crypto';
import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  CareRecordType,
  CareTaskStatus,
  MembershipRole,
  MembershipStatus,
  Prisma,
  PrismaService,
  TaskAssignmentMode,
  TaskRiskLevel,
} from '@hepet/database';
import type { CompleteCareTaskDto } from './dto/complete-care-task.dto';
import type { CreateExtraExecutionDto } from './dto/create-extra-execution.dto';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';
import type { ListCareTasksDto } from './dto/list-care-tasks.dto';
import type { SkipCareTaskDto } from './dto/skip-care-task.dto';
import type { UpdateCareTaskDto } from './dto/update-care-task.dto';

const directlyCompletableStatuses: CareTaskStatus[] = [
  CareTaskStatus.SCHEDULED,
  CareTaskStatus.ACTIVE,
  CareTaskStatus.OVERDUE,
];

export interface CompletionResponse {
  task: {
    id: string;
    status: CareTaskStatus;
    version: number;
    completedAt: string;
  };
  record: {
    id: string;
    actorUserId: string;
    performedAt: string;
    source: string;
  };
}

export interface TaskMutationResponse {
  task: {
    id: string;
    status: CareTaskStatus;
    version: number;
    name: string;
    assigneeUserId: string | null;
    assignmentMode: TaskAssignmentMode;
    assigneeUserIds: string[];
    scheduledStartAt: string;
    scheduledEndAt: string;
  };
  record?: {
    id: string;
    type: CareRecordType;
    actorUserId: string;
    performedAt: string;
    reasonCode: string | null;
    source: string;
  };
}

const taskManagerRoles: MembershipRole[] = [MembershipRole.CREATOR, MembershipRole.ADMIN];

@Injectable()
export class CareTasksService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly featureFlags?: FeatureFlagsService,
  ) {}

  async list(userId: string, householdId: string, query: ListCareTasksDto) {
    await this.requireMembership(this.prisma, userId, householdId);
    const now = new Date();
    const from = query.from ? new Date(query.from) : new Date(now.getTime() - 24 * 60 * 60 * 1000);
    const to = query.to ? new Date(query.to) : new Date(now.getTime() + 14 * 24 * 60 * 60 * 1000);
    if (from >= to) {
      throw new ConflictException('The task query start must be earlier than its end');
    }

    const tasks = await this.prisma.careTask.findMany({
      where: {
        householdId,
        scheduledStartAt: { gte: from, lt: to },
      },
      orderBy: [{ scheduledStartAt: 'asc' }, { id: 'asc' }],
      include: {
        pet: { select: { id: true, name: true, avatarUrl: true } },
        records: {
          where: { validity: 'VALID' },
          orderBy: { createdAt: 'desc' },
          take: 1,
          select: {
            id: true,
            actorUserId: true,
            type: true,
            performedAt: true,
            source: true,
          },
        },
      },
    });
    return tasks.map((task) => ({ ...task, displayStatus: this.displayStatus(task, now) }));
  }

  async complete(
    userId: string,
    householdId: string,
    taskId: string,
    input: CompleteCareTaskDto,
  ): Promise<CompletionResponse> {
    const requestHash = this.completionRequestHash(householdId, taskId, input);

    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId);
      const prior = await this.findIdempotentResponse<CompletionResponse>(
        transaction,
        userId,
        input.requestId,
        requestHash,
      );
      if (prior) {
        return prior;
      }

      const task = await transaction.careTask.findFirst({
        where: { id: taskId, householdId },
      });
      if (!task) {
        throw new NotFoundException('Care task does not exist');
      }
      if (task.riskLevel === 'HIGH' && input.source === 'NOTIFICATION') {
        throw new ConflictException({
          code: 'HIGH_RISK_CONFIRMATION_REQUIRED',
          message: 'High-risk tasks must be confirmed inside the app',
        });
      }

      const performedAt = input.performedAt ? new Date(input.performedAt) : new Date();
      const update = await transaction.careTask.updateMany({
        where: {
          id: taskId,
          householdId,
          version: input.expectedVersion,
          status: { in: directlyCompletableStatuses },
        },
        data: {
          status: CareTaskStatus.COMPLETED,
          completedAt: performedAt,
          version: { increment: 1 },
        },
      });
      if (update.count !== 1) {
        const racedRequest = await this.findIdempotentResponse<CompletionResponse>(
          transaction,
          userId,
          input.requestId,
          requestHash,
        );
        if (racedRequest) {
          return racedRequest;
        }
        await this.throwCompletionConflict(transaction, taskId);
      }

      const record = await transaction.careRecord.create({
        data: {
          taskId,
          actorUserId: userId,
          type: CareRecordType.COMPLETION,
          performedAt,
          source: input.source,
        },
        select: {
          id: true,
          actorUserId: true,
          performedAt: true,
          source: true,
        },
      });
      const completedTask = await transaction.careTask.findUniqueOrThrow({
        where: { id: taskId },
        select: { id: true, status: true, version: true, completedAt: true },
      });
      await this.cancelPendingNotifications(transaction, taskId, performedAt);
      const sequence = await this.nextHouseholdSequence(transaction, householdId);
      await transaction.changeEvent.create({
        data: {
          householdId,
          seq: sequence,
          resourceType: 'CARE_TASK',
          resourceId: taskId,
          resourceVer: completedTask.version,
          changeType: 'COMPLETED',
        },
      });
      await transaction.auditLog.create({
        data: {
          householdId,
          actorUserId: userId,
          action: 'CARE_TASK_COMPLETED',
          resourceType: 'CARE_TASK',
          resourceId: taskId,
          beforeData: { status: task.status, version: task.version },
          afterData: {
            status: completedTask.status,
            version: completedTask.version,
            completedAt: performedAt.toISOString(),
            recordId: record.id,
          },
        },
      });
      await transaction.outboxEvent.create({
        data: {
          aggregateType: 'CARE_TASK',
          aggregateId: taskId,
          eventType: 'CARE_TASK_COMPLETED',
          payload: {
            householdId,
            taskId,
            actorUserId: userId,
            changeSequence: sequence.toString(),
          },
        },
      });

      const response: CompletionResponse = {
        task: {
          id: completedTask.id,
          status: completedTask.status,
          version: completedTask.version,
          completedAt: completedTask.completedAt?.toISOString() ?? performedAt.toISOString(),
        },
        record: {
          id: record.id,
          actorUserId: record.actorUserId,
          performedAt: record.performedAt.toISOString(),
          source: record.source,
        },
      };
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

  async skip(
    userId: string,
    householdId: string,
    taskId: string,
    input: SkipCareTaskDto,
  ): Promise<TaskMutationResponse> {
    const requestHash = this.mutationRequestHash('SKIP', householdId, taskId, input);
    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId);
      const prior = await this.findIdempotentResponse<TaskMutationResponse>(
        transaction,
        userId,
        input.requestId,
        requestHash,
      );
      if (prior) return prior;

      const before = await transaction.careTask.findFirst({ where: { id: taskId, householdId } });
      if (!before) throw new NotFoundException('Care task does not exist');

      const performedAt = new Date();
      const updated = await transaction.careTask.updateMany({
        where: {
          id: taskId,
          householdId,
          version: input.expectedVersion,
          status: { in: directlyCompletableStatuses },
        },
        data: { status: CareTaskStatus.SKIPPED, version: { increment: 1 } },
      });
      if (updated.count !== 1) {
        throw new ConflictException({
          code: 'TASK_VERSION_CONFLICT',
          message: 'Task state changed; refresh before retrying',
        });
      }

      const record = await transaction.careRecord.create({
        data: {
          taskId,
          actorUserId: userId,
          type: CareRecordType.SKIP,
          performedAt,
          source: input.source,
          reasonCode: input.reasonCode,
        },
        select: {
          id: true,
          type: true,
          actorUserId: true,
          performedAt: true,
          reasonCode: true,
          source: true,
        },
      });
      const task = await transaction.careTask.findUniqueOrThrow({ where: { id: taskId } });
      await this.cancelPendingNotifications(transaction, taskId, performedAt);
      const sequence = await this.nextHouseholdSequence(transaction, householdId);
      await this.writeTaskMutationEvents(transaction, {
        householdId,
        userId,
        taskId,
        sequence,
        version: task.version,
        action: 'CARE_TASK_SKIPPED',
        beforeData: { status: before.status, version: before.version },
        afterData: {
          status: task.status,
          version: task.version,
          reasonCode: input.reasonCode,
          recordId: record.id,
        },
      });
      const response = this.taskMutationResponse(task, record);
      await this.saveIdempotentResponse(
        transaction,
        userId,
        input.requestId,
        requestHash,
        response,
      );
      return response;
    });
  }

  async update(
    userId: string,
    householdId: string,
    taskId: string,
    input: UpdateCareTaskDto,
  ): Promise<TaskMutationResponse> {
    const requestHash = this.mutationRequestHash('UPDATE', householdId, taskId, input);
    return this.prisma.$transaction(async (transaction) => {
      await this.requireMembership(transaction, userId, householdId, taskManagerRoles);
      const prior = await this.findIdempotentResponse<TaskMutationResponse>(
        transaction,
        userId,
        input.requestId,
        requestHash,
      );
      if (prior) return prior;

      const before = await transaction.careTask.findFirst({ where: { id: taskId, householdId } });
      if (!before) throw new NotFoundException('Care task does not exist');
      await this.requireAssignee(transaction, householdId, input.assigneeUserId);

      const scheduledStartAt = input.scheduledStartAt
        ? new Date(input.scheduledStartAt)
        : before.scheduledStartAt;
      const scheduledEndAt = input.scheduledEndAt
        ? new Date(input.scheduledEndAt)
        : before.scheduledEndAt;
      if (scheduledStartAt >= scheduledEndAt) {
        throw new ConflictException('Task start must be earlier than task end');
      }

      const editedAt = new Date();
      const status = input.cancel
        ? CareTaskStatus.CANCELED
        : this.displayStatus(
            { status: CareTaskStatus.SCHEDULED, scheduledStartAt, scheduledEndAt },
            editedAt,
          );
      const updated = await transaction.careTask.updateMany({
        where: {
          id: taskId,
          householdId,
          version: input.expectedVersion,
          status: { in: directlyCompletableStatuses },
          records: { none: {} },
        },
        data: {
          ...(input.name !== undefined ? { name: input.name.trim() } : {}),
          ...(input.assigneeUserId !== undefined
            ? {
                assigneeUserId: input.assigneeUserId,
                assignmentMode: TaskAssignmentMode.SINGLE,
                assigneeUserIds: [input.assigneeUserId],
              }
            : {}),
          scheduledStartAt,
          scheduledEndAt,
          status,
          manuallyEditedAt: editedAt,
          version: { increment: 1 },
        },
      });
      if (updated.count !== 1) {
        throw new ConflictException({
          code: 'TASK_NOT_EDITABLE',
          message: 'Started history, terminal tasks and tasks with records cannot be overwritten',
        });
      }

      const task = await transaction.careTask.findUniqueOrThrow({ where: { id: taskId } });
      await this.cancelPendingNotifications(transaction, taskId, editedAt);
      const sequence = await this.nextHouseholdSequence(transaction, householdId);
      const action = input.cancel ? 'CARE_TASK_CANCELED' : 'CARE_TASK_OVERRIDDEN';
      await this.writeTaskMutationEvents(transaction, {
        householdId,
        userId,
        taskId,
        sequence,
        version: task.version,
        action,
        beforeData: this.taskAuditData(before),
        afterData: this.taskAuditData(task),
      });
      const response = this.taskMutationResponse(task);
      await this.saveIdempotentResponse(
        transaction,
        userId,
        input.requestId,
        requestHash,
        response,
      );
      return response;
    });
  }

  async createExtraExecution(
    userId: string,
    householdId: string,
    taskId: string,
    input: CreateExtraExecutionDto,
  ): Promise<TaskMutationResponse> {
    const requestHash = this.mutationRequestHash('EXTRA_EXECUTION', householdId, taskId, input);
    return this.prisma.$transaction(async (transaction) => {
      const actorRole = await this.requireMembership(transaction, userId, householdId);
      await this.featureFlags?.assertEnabled(transaction, 'EXTRA_EXECUTION', userId, householdId);
      const prior = await this.findIdempotentResponse<TaskMutationResponse>(
        transaction,
        userId,
        input.requestId,
        requestHash,
      );
      if (prior) return prior;
      if (!input.confirmed) {
        throw new ConflictException({
          code: 'EXTRA_EXECUTION_CONFIRMATION_REQUIRED',
          message: 'Extra execution requires an explicit confirmation',
        });
      }
      const task = await transaction.careTask.findFirst({ where: { id: taskId, householdId } });
      if (!task) throw new NotFoundException('Care task does not exist');
      const needsManager =
        task.riskLevel === TaskRiskLevel.HIGH || task.riskLevel === TaskRiskLevel.MEDIUM;
      if (needsManager && !taskManagerRoles.includes(actorRole)) {
        throw new ForbiddenException('A manager must confirm extra execution for this risk level');
      }
      const primary = await transaction.careRecord.findFirst({
        where: {
          taskId,
          type: { in: [CareRecordType.COMPLETION, CareRecordType.CORRECTION] },
          validity: 'VALID',
        },
        select: { id: true },
      });
      if (!primary || task.status !== CareTaskStatus.COMPLETED) {
        throw new ConflictException({
          code: 'PRIMARY_COMPLETION_REQUIRED',
          message: 'An extra execution requires an existing valid primary completion',
        });
      }
      const changed = await transaction.careTask.updateMany({
        where: {
          id: taskId,
          householdId,
          status: CareTaskStatus.COMPLETED,
          version: input.expectedVersion,
        },
        data: { version: { increment: 1 } },
      });
      if (changed.count !== 1) {
        throw new ConflictException({
          code: 'TASK_VERSION_CONFLICT',
          message: 'Task state changed; refresh before retrying',
        });
      }
      const performedAt = input.performedAt ? new Date(input.performedAt) : new Date();
      const record = await transaction.careRecord.create({
        data: {
          taskId,
          actorUserId: userId,
          type: CareRecordType.EXTRA_EXECUTION,
          performedAt,
          source: 'APP',
          reasonCode: input.reasonCode,
          replacesRecordId: primary.id,
        },
        select: {
          id: true,
          type: true,
          actorUserId: true,
          performedAt: true,
          reasonCode: true,
          source: true,
        },
      });
      const updatedTask = await transaction.careTask.findUniqueOrThrow({ where: { id: taskId } });
      const sequence = await this.nextHouseholdSequence(transaction, householdId);
      await this.writeTaskMutationEvents(transaction, {
        householdId,
        userId,
        taskId,
        sequence,
        version: updatedTask.version,
        action: 'CARE_TASK_EXTRA_EXECUTION_RECORDED',
        beforeData: { status: task.status, version: task.version, primaryRecordId: primary.id },
        afterData: {
          status: updatedTask.status,
          version: updatedTask.version,
          extraRecordId: record.id,
          reasonCode: input.reasonCode,
        },
      });
      const response = this.taskMutationResponse(updatedTask, record);
      await this.saveIdempotentResponse(
        transaction,
        userId,
        input.requestId,
        requestHash,
        response,
      );
      return response;
    });
  }

  async audit(userId: string, householdId: string, taskId: string) {
    await this.requireMembership(this.prisma, userId, householdId);
    const task = await this.prisma.careTask.findFirst({
      where: { id: taskId, householdId },
      include: {
        records: {
          orderBy: { createdAt: 'asc' },
          include: { actor: { select: { id: true, nickname: true, avatarUrl: true } } },
        },
      },
    });
    if (!task) throw new NotFoundException('Care task does not exist');
    const resourceIds = [task.id, ...task.records.map((record) => record.id)];
    const auditLogs = await this.prisma.auditLog.findMany({
      where: {
        householdId,
        OR: [
          { resourceType: 'CARE_TASK', resourceId: task.id },
          { resourceType: 'CARE_RECORD', resourceId: { in: resourceIds } },
        ],
      },
      orderBy: { createdAt: 'asc' },
      include: { actor: { select: { id: true, nickname: true, avatarUrl: true } } },
    });
    return { task, auditLogs };
  }

  private displayStatus(
    task: { status: CareTaskStatus; scheduledStartAt: Date; scheduledEndAt: Date },
    now: Date,
  ): CareTaskStatus {
    if (task.status !== CareTaskStatus.SCHEDULED && task.status !== CareTaskStatus.ACTIVE) {
      return task.status;
    }
    if (now > task.scheduledEndAt) {
      return CareTaskStatus.OVERDUE;
    }
    if (now >= task.scheduledStartAt) {
      return CareTaskStatus.ACTIVE;
    }
    return CareTaskStatus.SCHEDULED;
  }

  private async findIdempotentResponse<T>(
    transaction: Prisma.TransactionClient,
    userId: string,
    requestId: string,
    requestHash: string,
  ): Promise<T | null> {
    const prior = await transaction.idempotencyRequest.findUnique({
      where: { userId_requestId: { userId, requestId } },
      select: { requestHash: true, responseBody: true },
    });
    if (!prior) {
      return null;
    }
    if (prior.requestHash !== requestHash) {
      throw new ConflictException('The requestId was already used for different input');
    }
    return prior.responseBody as unknown as T;
  }

  private async throwCompletionConflict(
    transaction: Prisma.TransactionClient,
    taskId: string,
  ): Promise<never> {
    const existing = await transaction.careRecord.findFirst({
      where: {
        taskId,
        type: { in: [CareRecordType.COMPLETION, CareRecordType.CORRECTION] },
        validity: 'VALID',
      },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true,
        type: true,
        actorUserId: true,
        performedAt: true,
        actor: { select: { nickname: true } },
      },
    });
    if (existing) {
      throw new ConflictException({
        code: 'TASK_ALREADY_COMPLETED',
        message: 'This task has already been completed',
        details: {
          recordId: existing.id,
          recordType: existing.type,
          actorUserId: existing.actorUserId,
          actorName: existing.actor?.nickname ?? existing.actorUserId,
          performedAt: existing.performedAt.toISOString(),
        },
      });
    }
    throw new ConflictException({
      code: 'TASK_VERSION_CONFLICT',
      message: 'Task state changed; refresh before retrying',
    });
  }

  private async requireMembership(
    database: Prisma.TransactionClient | PrismaService,
    userId: string,
    householdId: string,
    allowedRoles?: MembershipRole[],
  ): Promise<MembershipRole> {
    const membership = await database.membership.findFirst({
      where: { userId, householdId, status: MembershipStatus.ACTIVE },
      select: { role: true },
    });
    if (!membership) {
      throw new NotFoundException('Household does not exist or is not visible');
    }
    if (allowedRoles && !allowedRoles.includes(membership.role)) {
      throw new ForbiddenException('Current role cannot modify this task');
    }
    return membership.role;
  }

  private async requireAssignee(
    transaction: Prisma.TransactionClient,
    householdId: string,
    assigneeUserId?: string,
  ): Promise<void> {
    if (!assigneeUserId) return;
    const membership = await transaction.membership.findFirst({
      where: {
        householdId,
        userId: assigneeUserId,
        status: MembershipStatus.ACTIVE,
      },
      select: { id: true },
    });
    if (!membership) {
      throw new NotFoundException('Assignee is not an active household member');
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

  private async cancelPendingNotifications(
    transaction: Prisma.TransactionClient,
    taskId: string,
    canceledAt: Date,
  ): Promise<void> {
    await transaction.notification.updateMany({
      where: { taskId, status: { in: ['SCHEDULED', 'CLAIMED'] } },
      data: { status: 'CANCELED', canceledAt, claimId: null },
    });
  }

  private completionRequestHash(
    householdId: string,
    taskId: string,
    input: CompleteCareTaskDto,
  ): string {
    return createHash('sha256')
      .update(
        JSON.stringify({
          householdId,
          taskId,
          expectedVersion: input.expectedVersion,
          performedAt: input.performedAt ?? null,
          source: input.source,
        }),
      )
      .digest('hex');
  }

  private mutationRequestHash(
    action: string,
    householdId: string,
    taskId: string,
    input: object,
  ): string {
    return createHash('sha256')
      .update(this.stableJson({ action, householdId, taskId, input }))
      .digest('hex');
  }

  private stableJson(value: unknown): string {
    if (value === null || typeof value !== 'object') return JSON.stringify(value);
    if (Array.isArray(value)) return `[${value.map((item) => this.stableJson(item)).join(',')}]`;
    const record = value as Record<string, unknown>;
    return `{${Object.keys(record)
      .sort()
      .map((key) => `${JSON.stringify(key)}:${this.stableJson(record[key])}`)
      .join(',')}}`;
  }

  private async saveIdempotentResponse(
    transaction: Prisma.TransactionClient,
    userId: string,
    requestId: string,
    requestHash: string,
    response: TaskMutationResponse,
  ): Promise<void> {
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
  }

  private taskMutationResponse(
    task: {
      id: string;
      status: CareTaskStatus;
      version: number;
      name: string;
      assigneeUserId: string | null;
      assignmentMode: TaskAssignmentMode;
      assigneeUserIds: string[];
      scheduledStartAt: Date;
      scheduledEndAt: Date;
    },
    record?: {
      id: string;
      type: CareRecordType;
      actorUserId: string;
      performedAt: Date;
      reasonCode: string | null;
      source: string;
    },
  ): TaskMutationResponse {
    return {
      task: {
        id: task.id,
        status: task.status,
        version: task.version,
        name: task.name,
        assigneeUserId: task.assigneeUserId,
        assignmentMode: task.assignmentMode,
        assigneeUserIds: task.assigneeUserIds,
        scheduledStartAt: task.scheduledStartAt.toISOString(),
        scheduledEndAt: task.scheduledEndAt.toISOString(),
      },
      ...(record
        ? {
            record: {
              id: record.id,
              type: record.type,
              actorUserId: record.actorUserId,
              performedAt: record.performedAt.toISOString(),
              reasonCode: record.reasonCode,
              source: record.source,
            },
          }
        : {}),
    };
  }

  private async writeTaskMutationEvents(
    transaction: Prisma.TransactionClient,
    input: {
      householdId: string;
      userId: string;
      taskId: string;
      sequence: bigint;
      version: number;
      action: string;
      beforeData: Prisma.InputJsonObject;
      afterData: Prisma.InputJsonObject;
    },
  ): Promise<void> {
    await transaction.changeEvent.create({
      data: {
        householdId: input.householdId,
        seq: input.sequence,
        resourceType: 'CARE_TASK',
        resourceId: input.taskId,
        resourceVer: input.version,
        changeType: input.action.replace('CARE_TASK_', ''),
      },
    });
    await transaction.auditLog.create({
      data: {
        householdId: input.householdId,
        actorUserId: input.userId,
        action: input.action,
        resourceType: 'CARE_TASK',
        resourceId: input.taskId,
        beforeData: input.beforeData,
        afterData: input.afterData,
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
          actorUserId: input.userId,
          changeSequence: input.sequence.toString(),
        },
      },
    });
  }

  private taskAuditData(task: {
    name: string;
    assigneeUserId: string | null;
    assignmentMode: TaskAssignmentMode;
    assigneeUserIds: string[];
    scheduledStartAt: Date;
    scheduledEndAt: Date;
    status: CareTaskStatus;
    version: number;
  }): Prisma.InputJsonObject {
    return {
      name: task.name,
      assigneeUserId: task.assigneeUserId,
      assignmentMode: task.assignmentMode,
      assigneeUserIds: task.assigneeUserIds,
      scheduledStartAt: task.scheduledStartAt.toISOString(),
      scheduledEndAt: task.scheduledEndAt.toISOString(),
      status: task.status,
      version: task.version,
    };
  }
}
