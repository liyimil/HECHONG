import { createHash } from 'node:crypto';
import {
  CareRecordType,
  CareRecordValidity,
  CareTaskStatus,
  MembershipRole,
  PrismaService,
} from '@hepet/database';
import { validate } from 'class-validator';
import { CareRecordsService } from './care-records.service';
import { CorrectCareRecordDto } from './dto/correct-care-record.dto';

const userId = '11111111-1111-4111-8111-111111111111';
const managerUserId = '99999999-9999-4999-8999-999999999999';
const correctedActorUserId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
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
  it.each(['other actor', 'expired', 'high risk', 'corrected', 'read only', 'offline'])(
    'blocks unauthorized quick undo: %s',
    async (scenario) => {
      const transaction = createTransaction();
      transaction.membership.findFirst.mockResolvedValue({
        role: scenario === 'read only' ? MembershipRole.READ_ONLY : MembershipRole.MEMBER,
      });
      transaction.careRecord.findFirst.mockResolvedValue({
        actorUserId: scenario === 'other actor' ? managerUserId : userId,
        type: scenario === 'corrected' ? CareRecordType.CORRECTION : CareRecordType.COMPLETION,
        createdAt: new Date(Date.now() - (scenario === 'expired' ? 11_000 : 0)),
        performedAt: new Date(),
        source: scenario === 'offline' ? 'OFFLINE' : 'APP',
        task: { riskLevel: scenario === 'high risk' ? 'HIGH' : 'MEDIUM' },
      });
      await expect(
        serviceWith(transaction).revoke(userId, householdId, recordId, {
          requestId: '66666666-6666-4666-8666-666666666666',
          expectedTaskVersion: 1,
          reasonCode: 'NOT_PERFORMED',
        }),
      ).rejects.toMatchObject({ status: 403 });
      expect(transaction.careRecord.updateMany).not.toHaveBeenCalled();
    },
  );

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

  it('preserves the executor when a different manager corrects the completion time', async () => {
    const transaction = createTransaction();
    const result = await serviceWith(transaction).correct(managerUserId, householdId, recordId, {
      requestId: '77777777-7777-4777-8777-777777777777',
      expectedTaskVersion: 1,
      performedAt: '2026-07-18T08:05:00.000Z',
      reasonCode: 'WRONG_TIME',
      source: 'APP',
    });

    expect(result.originalRecord.validity).toBe(CareRecordValidity.SUPERSEDED);
    expect(result.appendedRecord.type).toBe(CareRecordType.CORRECTION);
    expect(result.appendedRecord.actorUserId).toBe(userId);
    expect(result.task.completedAt).toBe('2026-07-18T08:05:00.000Z');
    expect(transaction.careRecord.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({ data: { validity: CareRecordValidity.SUPERSEDED } }),
    );
    expect(transaction.careRecord.create).toHaveBeenCalledWith(
      expect.objectContaining({ data: expect.objectContaining({ actorUserId: userId }) }),
    );
    expect(transaction.auditLog.create).toHaveBeenCalledWith(
      expect.objectContaining({ data: expect.objectContaining({ actorUserId: managerUserId }) }),
    );
    expect(transaction.outboxEvent.create).toHaveBeenCalledTimes(1);
  });

  it('uses the requested active household member for a WRONG_ACTOR correction', async () => {
    const transaction = createTransaction();
    const result = await serviceWith(transaction).correct(managerUserId, householdId, recordId, {
      requestId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
      expectedTaskVersion: 1,
      performedAt: '2026-07-18T08:05:00.000Z',
      reasonCode: 'WRONG_ACTOR',
      performedByUserId: correctedActorUserId,
      source: 'APP',
    });

    expect(transaction.membership.findFirst).toHaveBeenLastCalledWith({
      where: {
        householdId,
        userId: correctedActorUserId,
        status: 'ACTIVE',
      },
      select: { id: true },
    });
    expect(transaction.careRecord.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ actorUserId: correctedActorUserId }),
      }),
    );
    expect(result.appendedRecord.actorUserId).toBe(correctedActorUserId);
  });

  it('rejects a WRONG_ACTOR correction when the requested executor is not active', async () => {
    const transaction = createTransaction();
    transaction.membership.findFirst
      .mockResolvedValueOnce({ role: MembershipRole.ADMIN })
      .mockResolvedValueOnce(null);

    await expect(
      serviceWith(transaction).correct(managerUserId, householdId, recordId, {
        requestId: 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
        expectedTaskVersion: 1,
        performedAt: '2026-07-18T08:05:00.000Z',
        reasonCode: 'WRONG_ACTOR',
        performedByUserId: correctedActorUserId,
        source: 'APP',
      }),
    ).rejects.toMatchObject({ response: { code: 'CORRECTED_ACTOR_NOT_ACTIVE' } });
    expect(transaction.careRecord.updateMany).not.toHaveBeenCalled();
  });

  it('rejects a WRONG_ACTOR correction without an executor before mutating records', async () => {
    const transaction = createTransaction();

    await expect(
      serviceWith(transaction).correct(managerUserId, householdId, recordId, {
        requestId: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
        expectedTaskVersion: 1,
        performedAt: '2026-07-18T08:05:00.000Z',
        reasonCode: 'WRONG_ACTOR',
        source: 'APP',
      }),
    ).rejects.toMatchObject({ response: { code: 'CORRECTED_ACTOR_REQUIRED' } });
    expect(transaction.careRecord.updateMany).not.toHaveBeenCalled();
  });

  it('requires performedByUserId when the correction reason is WRONG_ACTOR', async () => {
    const input = Object.assign(new CorrectCareRecordDto(), {
      requestId: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee',
      expectedTaskVersion: 1,
      performedAt: '2026-07-18T08:05:00.000Z',
      reasonCode: 'WRONG_ACTOR',
      source: 'APP',
    });

    const errors = await validate(input);

    expect(errors).toEqual(
      expect.arrayContaining([expect.objectContaining({ property: 'performedByUserId' })]),
    );
  });

  it('returns the committed response when an identical correction wins the record update race', async () => {
    const transaction = createTransaction();
    const input = {
      requestId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      expectedTaskVersion: 1,
      performedAt: '2026-07-18T08:05:00.000Z',
      reasonCode: 'WRONG_TIME' as const,
      source: 'APP' as const,
    };
    const response = {
      task: {
        id: taskId,
        status: CareTaskStatus.COMPLETED,
        version: 2,
        completedAt: input.performedAt,
      },
      originalRecord: { id: recordId, validity: CareRecordValidity.SUPERSEDED },
      appendedRecord: {
        id: '55555555-5555-4555-8555-555555555555',
        actorUserId: userId,
        type: CareRecordType.CORRECTION,
        validity: CareRecordValidity.VALID,
        replacesRecordId: recordId,
        performedAt: input.performedAt,
        reasonCode: input.reasonCode,
      },
    };
    const values = Object.entries(input).sort(([left], [right]) => left.localeCompare(right));
    const requestHash = createHash('sha256')
      .update(
        JSON.stringify({
          action: 'CORRECT',
          householdId,
          recordId,
          input: Object.fromEntries(values),
        }),
      )
      .digest('hex');
    transaction.careRecord.updateMany.mockResolvedValueOnce({ count: 0 });
    transaction.idempotencyRequest.findUnique
      .mockResolvedValueOnce(null)
      .mockResolvedValueOnce({ requestHash, responseBody: response });

    await expect(
      serviceWith(transaction).correct(managerUserId, householdId, recordId, input),
    ).resolves.toEqual(response);
    expect(transaction.idempotencyRequest.findUnique).toHaveBeenCalledTimes(2);
    expect(transaction.careTask.updateMany).not.toHaveBeenCalled();
    expect(transaction.careRecord.create).not.toHaveBeenCalled();
    expect(transaction.idempotencyRequest.create).not.toHaveBeenCalled();
  });

  it('rejects a corrected completion time in the future before mutating records', async () => {
    const transaction = createTransaction();

    await expect(
      serviceWith(transaction).correct(managerUserId, householdId, recordId, {
        requestId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        expectedTaskVersion: 1,
        performedAt: '2099-01-01T00:00:00.000Z',
        reasonCode: 'WRONG_TIME',
        source: 'APP',
      }),
    ).rejects.toMatchObject({
      response: { code: 'CARE_RECORD_TIME_IN_FUTURE' },
    });
    expect(transaction.membership.findFirst).toHaveBeenCalledTimes(1);
    expect(transaction.careRecord.updateMany).not.toHaveBeenCalled();
    expect(transaction.careTask.updateMany).not.toHaveBeenCalled();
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
