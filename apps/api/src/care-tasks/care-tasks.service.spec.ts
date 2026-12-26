import {
  CareRecordType,
  CareTaskStatus,
  MembershipRole,
  PrismaService,
  TaskAssignmentMode,
  TaskRiskLevel,
} from '@hepet/database';
import { CareTasksService } from './care-tasks.service';
import { FeatureFlagsService } from '../feature-flags/feature-flags.service';

const userId = '11111111-1111-4111-8111-111111111111';
const householdId = '22222222-2222-4222-8222-222222222222';
const taskId = '33333333-3333-4333-8333-333333333333';
const requestId = '44444444-4444-4444-8444-444444444444';

function createCompletableTransaction() {
  let idempotency: { requestHash: string; responseBody: unknown } | null = null;
  const task = {
    id: taskId,
    householdId,
    status: CareTaskStatus.ACTIVE,
    riskLevel: TaskRiskLevel.HIGH,
    version: 1,
  };
  const completedAt = new Date('2026-07-18T08:03:00.000Z');
  const transaction = {
    idempotencyRequest: {
      findUnique: jest.fn(() => idempotency),
      create: jest.fn((argument: { data: { requestHash: string; responseBody: unknown } }) => {
        idempotency = {
          requestHash: argument.data.requestHash,
          responseBody: argument.data.responseBody,
        };
        return {};
      }),
    },
    careTask: {
      findFirst: jest.fn().mockResolvedValue(task),
      updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      findUniqueOrThrow: jest.fn().mockResolvedValue({
        id: taskId,
        status: CareTaskStatus.COMPLETED,
        version: 2,
        completedAt,
      }),
    },
    membership: { findFirst: jest.fn().mockResolvedValue({ id: 'membership-id' }) },
    careRecord: {
      create: jest.fn().mockResolvedValue({
        id: '55555555-5555-4555-8555-555555555555',
        actorUserId: userId,
        performedAt: completedAt,
        source: 'APP',
      }),
      findFirst: jest.fn(),
    },
    notification: { updateMany: jest.fn().mockResolvedValue({ count: 0 }) },
    household: { update: jest.fn().mockResolvedValue({ changeSeq: 7n }) },
    changeEvent: { create: jest.fn().mockResolvedValue({}) },
    auditLog: { create: jest.fn().mockResolvedValue({}) },
    outboxEvent: { create: jest.fn().mockResolvedValue({}) },
  };
  return transaction;
}

describe('CareTasksService', () => {
  it('returns the stored result for a repeated request without creating another record', async () => {
    const transaction = createCompletableTransaction();
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;
    const service = new CareTasksService(prisma);
    const input = {
      requestId,
      expectedVersion: 1,
      performedAt: '2026-07-18T08:03:00.000Z',
      source: 'APP' as const,
    };

    const first = await service.complete(userId, householdId, taskId, input);
    const repeated = await service.complete(userId, householdId, taskId, input);

    expect(repeated).toEqual(first);
    expect(transaction.careTask.updateMany).toHaveBeenCalledTimes(1);
    expect(transaction.careRecord.create).toHaveBeenCalledTimes(1);
    expect(transaction.outboxEvent.create).toHaveBeenCalledTimes(1);
    expect(transaction.notification.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { taskId, status: { in: ['SCHEDULED', 'CLAIMED'] } },
        data: expect.objectContaining({ status: 'CANCELED' }),
      }),
    );
    const recordArgument = transaction.careRecord.create.mock.calls[0]?.[0] as unknown as {
      data: { type: CareRecordType };
    };
    expect(recordArgument.data.type).toBe(CareRecordType.COMPLETION);
  });

  it('returns a stable conflict with the original actor when the task is already complete', async () => {
    const transaction = createCompletableTransaction();
    transaction.careTask.updateMany.mockResolvedValue({ count: 0 });
    transaction.careRecord.findFirst.mockResolvedValue({
      id: '55555555-5555-4555-8555-555555555555',
      actorUserId: '66666666-6666-4666-8666-666666666666',
      performedAt: new Date('2026-07-18T08:03:00.000Z'),
    });
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;
    const service = new CareTasksService(prisma);

    const completion = service.complete(userId, householdId, taskId, {
      requestId,
      expectedVersion: 1,
      source: 'APP',
    });
    await expect(completion).rejects.toMatchObject({
      status: 409,
      response: expect.objectContaining({ code: 'TASK_ALREADY_COMPLETED' }),
    });
    expect(transaction.careRecord.create).not.toHaveBeenCalled();
    expect(transaction.careRecord.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          taskId,
          type: { in: [CareRecordType.COMPLETION, CareRecordType.CORRECTION] },
          validity: 'VALID',
        },
      }),
    );
  });

  it('requires in-app confirmation for a high-risk notification action', async () => {
    const transaction = createCompletableTransaction();
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await expect(
      new CareTasksService(prisma).complete(userId, householdId, taskId, {
        requestId,
        expectedVersion: 1,
        source: 'NOTIFICATION',
      }),
    ).rejects.toMatchObject({
      response: expect.objectContaining({ code: 'HIGH_RISK_CONFIRMATION_REQUIRED' }),
    });
    expect(transaction.careTask.updateMany).not.toHaveBeenCalled();
  });

  it('skips idempotently with a distinct skip record and reason', async () => {
    let prior: { requestHash: string; responseBody: unknown } | null = null;
    const baseTask = {
      id: taskId,
      householdId,
      status: CareTaskStatus.ACTIVE,
      riskLevel: TaskRiskLevel.MEDIUM,
      version: 1,
      name: 'Breakfast',
      assigneeUserId: null,
      assignmentMode: TaskAssignmentMode.EVERYONE,
      assigneeUserIds: [],
      scheduledStartAt: new Date('2026-07-18T08:00:00.000Z'),
      scheduledEndAt: new Date('2026-07-18T09:00:00.000Z'),
    };
    const transaction = {
      idempotencyRequest: {
        findUnique: jest.fn(() => prior),
        create: jest.fn((argument: { data: { requestHash: string; responseBody: unknown } }) => {
          prior = argument.data;
          return {};
        }),
      },
      careTask: {
        findFirst: jest.fn().mockResolvedValue(baseTask),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
        findUniqueOrThrow: jest.fn().mockResolvedValue({
          ...baseTask,
          status: CareTaskStatus.SKIPPED,
          version: 2,
        }),
      },
      membership: { findFirst: jest.fn().mockResolvedValue({ role: MembershipRole.MEMBER }) },
      careRecord: {
        create: jest.fn().mockResolvedValue({
          id: '88888888-8888-4888-8888-888888888888',
          type: CareRecordType.SKIP,
          actorUserId: userId,
          performedAt: new Date('2026-07-18T08:05:00.000Z'),
          reasonCode: 'NOT_NEEDED',
          source: 'APP',
        }),
      },
      notification: { updateMany: jest.fn().mockResolvedValue({ count: 2 }) },
      household: { update: jest.fn().mockResolvedValue({ changeSeq: 8n }) },
      changeEvent: { create: jest.fn().mockResolvedValue({}) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      outboxEvent: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;
    const service = new CareTasksService(prisma);
    const input = {
      requestId,
      expectedVersion: 1,
      reasonCode: 'NOT_NEEDED' as const,
      source: 'APP' as const,
    };

    const first = await service.skip(userId, householdId, taskId, input);
    const repeated = await service.skip(userId, householdId, taskId, input);

    expect(repeated).toEqual(first);
    expect(transaction.careRecord.create).toHaveBeenCalledTimes(1);
    expect(transaction.careRecord.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          type: CareRecordType.SKIP,
          reasonCode: 'NOT_NEEDED',
        }),
      }),
    );
  });

  it('reschedules an overdue instance and cancels its old reminders in the same transaction', async () => {
    const baseTask = {
      id: taskId,
      householdId,
      status: CareTaskStatus.OVERDUE,
      riskLevel: TaskRiskLevel.LOW,
      version: 1,
      name: 'Walk',
      assigneeUserId: null,
      assignmentMode: TaskAssignmentMode.EVERYONE,
      assigneeUserIds: [],
      scheduledStartAt: new Date('2026-07-19T08:00:00.000Z'),
      scheduledEndAt: new Date('2026-07-19T09:00:00.000Z'),
    };
    const transaction = {
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      membership: { findFirst: jest.fn().mockResolvedValue({ role: MembershipRole.ADMIN }) },
      careTask: {
        findFirst: jest.fn().mockResolvedValue(baseTask),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
        findUniqueOrThrow: jest.fn().mockResolvedValue({
          ...baseTask,
          name: 'Evening walk',
          version: 2,
          manuallyEditedAt: new Date(),
        }),
      },
      notification: { updateMany: jest.fn().mockResolvedValue({ count: 2 }) },
      household: { update: jest.fn().mockResolvedValue({ changeSeq: 9n }) },
      changeEvent: { create: jest.fn().mockResolvedValue({}) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      outboxEvent: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await new CareTasksService(prisma).update(userId, householdId, taskId, {
      requestId,
      expectedVersion: 1,
      name: 'Evening walk',
      scheduledStartAt: new Date(Date.now() + 3600000).toISOString(),
      scheduledEndAt: new Date(Date.now() + 7200000).toISOString(),
    });

    expect(transaction.notification.updateMany).toHaveBeenCalledWith({
      where: { taskId, status: { in: ['SCHEDULED', 'CLAIMED'] } },
      data: { status: 'CANCELED', canceledAt: expect.any(Date), claimId: null },
    });
    expect(transaction.careTask.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({ records: { none: {} } }),
        data: expect.objectContaining({
          status: CareTaskStatus.SCHEDULED,
          manuallyEditedAt: expect.any(Date),
        }),
      }),
    );
  });

  it('appends a manager-confirmed extra execution without replacing the primary record', async () => {
    const completedTask = {
      id: taskId,
      householdId,
      status: CareTaskStatus.COMPLETED,
      riskLevel: TaskRiskLevel.HIGH,
      version: 2,
      name: 'Medication',
      assigneeUserId: userId,
      assignmentMode: TaskAssignmentMode.SINGLE,
      assigneeUserIds: [userId],
      scheduledStartAt: new Date('2026-07-18T08:00:00.000Z'),
      scheduledEndAt: new Date('2026-07-18T09:00:00.000Z'),
    };
    const recordCreate = jest.fn().mockResolvedValue({
      id: '99999999-9999-4999-8999-999999999999',
      type: CareRecordType.EXTRA_EXECUTION,
      actorUserId: userId,
      performedAt: new Date('2026-07-18T08:30:00.000Z'),
      reasonCode: 'VET_INSTRUCTION',
      source: 'APP',
    });
    const transaction = {
      membership: { findFirst: jest.fn().mockResolvedValue({ role: MembershipRole.ADMIN }) },
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      careTask: {
        findFirst: jest.fn().mockResolvedValue(completedTask),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
        findUniqueOrThrow: jest.fn().mockResolvedValue({ ...completedTask, version: 3 }),
      },
      careRecord: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        }),
        create: recordCreate,
      },
      household: { update: jest.fn().mockResolvedValue({ changeSeq: 10n }) },
      changeEvent: { create: jest.fn().mockResolvedValue({}) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      outboxEvent: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    const assertEnabled = jest.fn().mockResolvedValue(undefined);
    const featureFlags = { assertEnabled } as unknown as FeatureFlagsService;
    const response = await new CareTasksService(prisma, featureFlags).createExtraExecution(
      userId,
      householdId,
      taskId,
      {
        requestId,
        expectedVersion: 2,
        confirmed: true,
        reasonCode: 'VET_INSTRUCTION',
        performedAt: '2026-07-18T08:30:00.000Z',
      },
    );

    expect(response.task.status).toBe(CareTaskStatus.COMPLETED);
    expect(assertEnabled).toHaveBeenCalledWith(transaction, 'EXTRA_EXECUTION', userId, householdId);
    expect(response.record?.type).toBe(CareRecordType.EXTRA_EXECUTION);
    expect(recordCreate).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({
          type: CareRecordType.EXTRA_EXECUTION,
          replacesRecordId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        }),
      }),
    );
  });

  it('returns the actor summary for each care-record audit log', async () => {
    const recordId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    const auditLogs = [
      {
        id: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        action: 'CARE_RECORD_CORRECTED',
        resourceType: 'CARE_RECORD',
        resourceId: recordId,
        actor: { id: userId, nickname: 'Manager', avatarUrl: 'https://example.com/avatar.png' },
      },
    ];
    const findMany = jest.fn().mockResolvedValue(auditLogs);
    const prisma = {
      membership: {
        findFirst: jest.fn().mockResolvedValue({ role: MembershipRole.MEMBER }),
      },
      careTask: {
        findFirst: jest.fn().mockResolvedValue({
          id: taskId,
          records: [{ id: recordId }],
        }),
      },
      auditLog: { findMany },
    } as unknown as PrismaService;

    const result = await new CareTasksService(prisma).audit(userId, householdId, taskId);

    expect(result.auditLogs).toEqual(auditLogs);
    expect(findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        include: {
          actor: { select: { id: true, nickname: true, avatarUrl: true } },
        },
      }),
    );
  });
});
