import {
  CareRecordType,
  CareRecordValidity,
  CareTaskStatus,
  MembershipRole,
  PrismaService,
} from '@hepet/database';
import { CareRecordsService } from './care-records.service';

const userId = '11111111-1111-4111-8111-111111111111';
const householdId = '22222222-2222-4222-8222-222222222222';
const taskId = '33333333-3333-4333-8333-333333333333';
const recordId = '44444444-4444-4444-8444-444444444444';

function createTransaction() {
  const task: {
    id: string;
    householdId: string;
    status: CareTaskStatus;
    version: number;
    completedAt: Date | null;
    scheduledStartAt: Date;
    scheduledEndAt: Date;
  } = {
    id: taskId,
    householdId,
    status: CareTaskStatus.COMPLETED,
    version: 1,
    completedAt: new Date('2026-07-18T08:03:00.000Z'),
    scheduledStartAt: new Date('2020-07-18T08:00:00.000Z'),
    scheduledEndAt: new Date('2020-07-18T09:00:00.000Z'),
  };
  let nextTask = { ...task };
  const original = {
    id: recordId,
    taskId,
    actorUserId: userId,
    type: CareRecordType.COMPLETION,
    validity: CareRecordValidity.VALID,
    performedAt: task.completedAt,
    source: 'APP',
    reasonCode: null,
    replacesRecordId: null,
    createdAt: task.completedAt,
    task,
  };
  const transaction = {
    idempotencyRequest: {
      findUnique: jest.fn().mockResolvedValue(null),
      create: jest.fn().mockResolvedValue({}),
    },
    membership: { findFirst: jest.fn().mockResolvedValue({ role: MembershipRole.ADMIN }) },
    careRecord: {
      findFirst: jest.fn().mockResolvedValue(original),
      updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      create: jest.fn((argument: { data: Record<string, unknown> }) => ({
        id: '55555555-5555-4555-8555-555555555555',
        validity: CareRecordValidity.VALID,
        reasonCode: null,
        ...argument.data,
      })),
    },
    careTask: {
      updateMany: jest.fn((argument: { data: Record<string, unknown> }) => {
        nextTask = {
          ...nextTask,
          status: argument.data.status as CareTaskStatus,
          completedAt: (argument.data.completedAt as Date | null) ?? null,
          version: 2,
        };
        return { count: 1 };
      }),
      findUniqueOrThrow: jest.fn(() => nextTask),
    },
    household: { update: jest.fn().mockResolvedValue({ changeSeq: 9n }) },
    changeEvent: { create: jest.fn().mockResolvedValue({}) },
    auditLog: { create: jest.fn().mockResolvedValue({}) },
    outboxEvent: { create: jest.fn().mockResolvedValue({}) },
  };
  return transaction;
}

function serviceWith(transaction: ReturnType<typeof createTransaction>): CareRecordsService {
  const prisma = {
    $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
      callback(transaction),
    ),
  } as unknown as PrismaService;
  return new CareRecordsService(prisma);
}

describe('CareRecordsService', () => {
  it('revokes by appending a revocation record and reopens the task by current time', async () => {
    const transaction = createTransaction();
    const result = await serviceWith(transaction).revoke(userId, householdId, recordId, {
      requestId: '66666666-6666-4666-8666-666666666666',
      expectedTaskVersion: 1,
      reasonCode: 'NOT_PERFORMED',
    });

    expect(result.originalRecord.validity).toBe(CareRecordValidity.REVOKED);
    expect(result.appendedRecord.type).toBe(CareRecordType.REVOCATION);
    expect(result.task.status).toBe(CareTaskStatus.OVERDUE);
    expect(transaction.careRecord.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({ data: { validity: CareRecordValidity.REVOKED } }),
    );
    expect(transaction.idempotencyRequest.create).toHaveBeenCalledTimes(1);
  });

  it('supersedes the old completion and appends a corrected completion fact', async () => {
    const transaction = createTransaction();
    const result = await serviceWith(transaction).correct(userId, householdId, recordId, {
      requestId: '77777777-7777-4777-8777-777777777777',
      expectedTaskVersion: 1,
      performedAt: '2026-07-18T08:05:00.000Z',
      reasonCode: 'WRONG_TIME',
      source: 'APP',
    });

    expect(result.originalRecord.validity).toBe(CareRecordValidity.SUPERSEDED);
    expect(result.appendedRecord.type).toBe(CareRecordType.CORRECTION);
    expect(result.task.completedAt).toBe('2026-07-18T08:05:00.000Z');
    expect(transaction.careRecord.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({ data: { validity: CareRecordValidity.SUPERSEDED } }),
    );
    expect(transaction.outboxEvent.create).toHaveBeenCalledTimes(1);
  });

  it('does not let revoking an extra execution reopen the primary task', async () => {
    const transaction = createTransaction();
    transaction.careRecord.findFirst.mockResolvedValueOnce({
      ...(await transaction.careRecord.findFirst()),
      type: CareRecordType.EXTRA_EXECUTION,
    });

    await expect(
      serviceWith(transaction).revoke(userId, householdId, recordId, {
        requestId: '88888888-8888-4888-8888-888888888888',
        expectedTaskVersion: 1,
        reasonCode: 'NOT_PERFORMED',
      }),
    ).rejects.toMatchObject({ response: { code: 'RECORD_NOT_REVOCABLE' } });
    expect(transaction.careTask.updateMany).not.toHaveBeenCalled();
  });
});
