import { ConflictException } from '@nestjs/common';
import { DeletionTargetType, PrismaService } from '@hepet/database';
import { AccountService } from './account.service';

const userId = '11111111-1111-4111-8111-111111111111';

describe('AccountService', () => {
  it('withdraws privacy consent and removes all active push registrations', async () => {
    const transaction = {
      user: { findUnique: jest.fn().mockResolvedValue({ id: userId }) },
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      privacyConsent: { updateMany: jest.fn().mockResolvedValue({ count: 1 }) },
      device: { updateMany: jest.fn().mockResolvedValue({ count: 2 }) },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await new AccountService(prisma).withdrawPrivacyConsent(userId, {
      requestId: '99999999-9999-4999-8999-999999999999',
    });

    expect(transaction.privacyConsent.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({ where: { userId, revokedAt: null } }),
    );
    expect(transaction.device.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ pushProvider: null, pushTokenEncrypted: null }),
      }),
    );
  });

  it('revokes all credentials and schedules deletion only for the authenticated account', async () => {
    const transaction = {
      user: {
        findUnique: jest.fn().mockResolvedValue({ id: userId, deletionRequestedAt: null }),
        update: jest.fn().mockResolvedValue({}),
      },
      idempotencyRequest: {
        findUnique: jest.fn().mockResolvedValue(null),
        create: jest.fn().mockResolvedValue({}),
      },
      membership: {
        findMany: jest.fn().mockResolvedValue([]),
        updateMany: jest.fn().mockResolvedValue({ count: 1 }),
      },
      device: { updateMany: jest.fn().mockResolvedValue({ count: 2 }) },
      privacyConsent: { updateMany: jest.fn().mockResolvedValue({ count: 1 }) },
      deletionRequest: {
        create: jest
          .fn()
          .mockImplementation(({ data }) =>
            Promise.resolve({ id: '22222222-2222-4222-8222-222222222222', ...data }),
          ),
      },
      auditLog: { create: jest.fn().mockResolvedValue({}) },
      outboxEvent: { create: jest.fn().mockResolvedValue({}) },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await new AccountService(prisma).requestDeletion(
      {
        userId,
        deviceId: '33333333-3333-4333-8333-333333333333',
        authenticatedAt: new Date(),
      },
      { requestId: '44444444-4444-4444-8444-444444444444', confirmationText: '注销账号' },
    );

    expect(transaction.device.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ refreshTokenHash: null, pushTokenEncrypted: null }),
      }),
    );
    expect(transaction.deletionRequest.create).toHaveBeenCalledWith(
      expect.objectContaining({
        data: expect.objectContaining({ targetType: DeletionTargetType.ACCOUNT }),
      }),
    );
  });

  it('requires transfer or deletion of every household owned by the account', async () => {
    const transaction = {
      user: { findUnique: jest.fn().mockResolvedValue({ id: userId, deletionRequestedAt: null }) },
      idempotencyRequest: { findUnique: jest.fn().mockResolvedValue(null) },
      membership: {
        findMany: jest
          .fn()
          .mockResolvedValue([{ householdId: '55555555-5555-4555-8555-555555555555' }]),
      },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (value: typeof transaction) => Promise<unknown>) =>
        callback(transaction),
      ),
    } as unknown as PrismaService;

    await expect(
      new AccountService(prisma).requestDeletion(
        {
          userId,
          deviceId: '33333333-3333-4333-8333-333333333333',
          authenticatedAt: new Date(),
        },
        { requestId: '44444444-4444-4444-8444-444444444444', confirmationText: '注销账号' },
      ),
    ).rejects.toBeInstanceOf(ConflictException);
  });
});
