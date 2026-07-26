import { DeletionStatus, DeletionTargetType, PrismaService } from '@hepet/database';
import { DeletionProcessorService } from './deletion-processor.service';

describe('DeletionProcessorService', () => {
  it('claims and anonymizes a due account without deleting its audit identity row', async () => {
    const requestId = '11111111-1111-4111-8111-111111111111';
    const userId = '22222222-2222-4222-8222-222222222222';
    const userUpdate = jest.fn().mockResolvedValue({});
    const externalIdentityDeleteMany = jest.fn().mockResolvedValue({ count: 1 });
    const deletionRequestUpdate = jest.fn().mockResolvedValue({});
    const transaction = {
      deletionRequest: {
        findFirstOrThrow: jest.fn().mockResolvedValue({
          id: requestId,
          targetType: DeletionTargetType.ACCOUNT,
          targetId: userId,
        }),
        update: deletionRequestUpdate,
      },
      device: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      externalIdentity: { deleteMany: externalIdentityDeleteMany },
      privacyConsent: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      notificationPreference: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      notification: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      idempotencyRequest: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      membership: { updateMany: jest.fn().mockResolvedValue({ count: 1 }) },
      user: { update: userUpdate },
    };
    const prismaUpdateMany = jest.fn().mockResolvedValue({ count: 1 });
    const prisma = {
      deletionRequest: {
        findMany: jest.fn().mockResolvedValue([{ id: requestId }]),
        updateMany: prismaUpdateMany,
      },
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    const count = await new DeletionProcessorService(prisma).processDueRequests(
      new Date('2026-07-25T08:00:00.000Z'),
    );

    expect(count).toBe(1);
    expect(userUpdate).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: userId },
        data: expect.objectContaining({ phoneHash: null, nickname: '已注销用户' }),
      }),
    );
    expect(externalIdentityDeleteMany).toHaveBeenCalledWith({ where: { userId } });
    expect(deletionRequestUpdate).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ status: DeletionStatus.COMPLETED }),
      }),
    );
  });

  it('erases household data and anonymizes the household record', async () => {
    const requestId = 'aaaa1111-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    const householdId = 'bbbb2222-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
    const invitationDeleteMany = jest.fn().mockResolvedValue({ count: 2 });
    const attachmentUpdateMany = jest.fn().mockResolvedValue({ count: 4 });
    const petUpdateMany = jest.fn().mockResolvedValue({ count: 1 });
    const householdUpdate = jest.fn().mockResolvedValue({});
    const deletionRequestUpdate = jest.fn().mockResolvedValue({});
    const transaction = {
      deletionRequest: {
        findFirstOrThrow: jest.fn().mockResolvedValue({
          id: requestId,
          targetType: DeletionTargetType.HOUSEHOLD,
          targetId: householdId,
        }),
        update: deletionRequestUpdate,
      },
      invitation: { deleteMany: invitationDeleteMany },
      notification: { deleteMany: jest.fn().mockResolvedValue({ count: 5 }) },
      notificationPreference: { deleteMany: jest.fn().mockResolvedValue({ count: 3 }) },
      attachment: { updateMany: attachmentUpdateMany },
      membership: { updateMany: jest.fn().mockResolvedValue({ count: 2 }) },
      pet: { updateMany: petUpdateMany },
      medication: { updateMany: jest.fn().mockResolvedValue({ count: 2 }) },
      carePlan: { updateMany: jest.fn().mockResolvedValue({ count: 3 }) },
      careTask: { updateMany: jest.fn().mockResolvedValue({ count: 10 }) },
      household: { update: householdUpdate },
    };
    const prisma = {
      deletionRequest: {
        findMany: jest.fn().mockResolvedValue([{ id: requestId }]),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    const count = await new DeletionProcessorService(prisma).processDueRequests(
      new Date('2026-07-25T08:00:00.000Z'),
    );

    expect(count).toBe(1);
    expect(invitationDeleteMany).toHaveBeenCalledWith({ where: { householdId } });
    expect(attachmentUpdateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { householdId, status: { not: 'DELETED' } },
        data: expect.objectContaining({ status: 'DELETED' }),
      }),
    );
    expect(petUpdateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { householdId },
        data: expect.objectContaining({ name: '已删除宠物' }),
      }),
    );
    expect(householdUpdate).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: householdId },
        data: expect.objectContaining({ name: '已删除家庭' }),
      }),
    );
    expect(deletionRequestUpdate).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ status: DeletionStatus.COMPLETED }),
      }),
    );
  });

  it('transitions to BLOCKED when processOne throws', async () => {
    const requestId = 'cccc3333-cccc-4ccc-8ccc-cccccccccccc';
    const transaction = {
      deletionRequest: {
        findFirstOrThrow: jest.fn().mockRejectedValue(new Error('DB connection lost')),
        update: jest.fn(),
      },
    };
    const prismaUpdateMany = jest
      .fn()
      .mockResolvedValueOnce({ count: 1 })
      .mockResolvedValueOnce({ count: 1 });
    const prisma = {
      deletionRequest: {
        findMany: jest.fn().mockResolvedValue([{ id: requestId }]),
        updateMany: prismaUpdateMany,
      },
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    const count = await new DeletionProcessorService(prisma).processDueRequests(
      new Date('2026-07-25T08:00:00.000Z'),
    );

    expect(count).toBe(0);
    expect(prismaUpdateMany).toHaveBeenLastCalledWith(
      expect.objectContaining({
        where: { id: requestId, status: DeletionStatus.PROCESSING },
        data: { status: DeletionStatus.BLOCKED },
      }),
    );
  });

  it('skips already-claimed requests (idempotent claim)', async () => {
    const requestId = 'dddd4444-dddd-4ddd-8ddd-dddddddddddd';
    const transactionFn = jest.fn();
    const prisma = {
      deletionRequest: {
        findMany: jest.fn().mockResolvedValue([{ id: requestId }]),
        updateMany: jest.fn().mockResolvedValue({ count: 0 }),
      },
      $transaction: transactionFn,
    } as unknown as PrismaService;

    const count = await new DeletionProcessorService(prisma).processDueRequests(
      new Date('2026-07-25T08:00:00.000Z'),
    );

    expect(count).toBe(0);
    expect(transactionFn).not.toHaveBeenCalled();
  });
});
