import { DeletionStatus, DeletionTargetType, PrismaService } from '@hepet/database';
import { DeletionProcessorService } from './deletion-processor.service';

describe('DeletionProcessorService', () => {
  it('claims and anonymizes a due account without deleting its audit identity row', async () => {
    const requestId = '11111111-1111-4111-8111-111111111111';
    const userId = '22222222-2222-4222-8222-222222222222';
    const transaction = {
      deletionRequest: {
        findFirstOrThrow: jest.fn().mockResolvedValue({
          id: requestId,
          targetType: DeletionTargetType.ACCOUNT,
          targetId: userId,
        }),
        update: jest.fn().mockResolvedValue({}),
      },
      device: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      externalIdentity: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      privacyConsent: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      notificationPreference: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      notification: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      idempotencyRequest: { deleteMany: jest.fn().mockResolvedValue({ count: 1 }) },
      membership: { updateMany: jest.fn().mockResolvedValue({ count: 1 }) },
      user: { update: jest.fn().mockResolvedValue({}) },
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
    expect(transaction.user.update).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { id: userId },
        data: expect.objectContaining({ phoneHash: null, nickname: '已注销用户' }),
      }),
    );
    expect(transaction.externalIdentity.deleteMany).toHaveBeenCalledWith({ where: { userId } });
    expect(transaction.deletionRequest.update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ status: DeletionStatus.COMPLETED }),
      }),
    );
  });
});
