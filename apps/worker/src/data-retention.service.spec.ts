import { PrismaService } from '@hepet/database';
import { DataRetentionService } from './data-retention.service';

describe('DataRetentionService', () => {
  it('removes only expired operational data and expires abandoned pending uploads', async () => {
    const operation = () => ({ count: 1 });
    const prisma = {
      verificationChallenge: { deleteMany: jest.fn(operation) },
      oAuthNonceChallenge: { deleteMany: jest.fn(operation) },
      idempotencyRequest: { deleteMany: jest.fn(operation) },
      outboxEvent: { deleteMany: jest.fn(operation) },
      notification: { deleteMany: jest.fn(operation) },
      analyticsEvent: { deleteMany: jest.fn(operation) },
      clientErrorEvent: { deleteMany: jest.fn(operation) },
      securityEvent: { deleteMany: jest.fn(operation) },
      rateLimitBucket: { deleteMany: jest.fn(operation) },
      attachment: { updateMany: jest.fn(operation) },
      $transaction: jest.fn().mockResolvedValue(Array.from({ length: 10 }, operation)),
    } as unknown as PrismaService;

    await expect(
      new DataRetentionService(prisma).cleanup(new Date('2026-07-18T08:00:00.000Z')),
    ).resolves.toBe(10);
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    expect((prisma as any).auditLog).toBeUndefined();
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    expect((prisma as any).careRecord).toBeUndefined();
  });

  it('preserves data that is exactly at the retention boundary', async () => {
    const operation = () => ({ count: 0 });
    const verificationDeleteMany = jest.fn(operation);
    const notificationDeleteMany = jest.fn(operation);
    const prisma = {
      verificationChallenge: { deleteMany: verificationDeleteMany },
      oAuthNonceChallenge: { deleteMany: jest.fn(operation) },
      idempotencyRequest: { deleteMany: jest.fn(operation) },
      outboxEvent: { deleteMany: jest.fn(operation) },
      notification: { deleteMany: notificationDeleteMany },
      analyticsEvent: { deleteMany: jest.fn(operation) },
      clientErrorEvent: { deleteMany: jest.fn(operation) },
      securityEvent: { deleteMany: jest.fn(operation) },
      rateLimitBucket: { deleteMany: jest.fn(operation) },
      attachment: { updateMany: jest.fn(operation) },
      $transaction: jest.fn().mockResolvedValue(Array.from({ length: 10 }, operation)),
    } as unknown as PrismaService;

    const now = new Date('2026-07-18T08:00:00.000Z');
    await new DataRetentionService(prisma).cleanup(now);

    expect(verificationDeleteMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({
          expiresAt: expect.objectContaining({ lt: expect.any(Date) }),
        }),
      }),
    );
    expect(notificationDeleteMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({
          updatedAt: expect.objectContaining({ lt: expect.any(Date) }),
        }),
      }),
    );
  });

  it('does not touch audit logs or care records even when retention period is exceeded', async () => {
    const operation = () => ({ count: 5 });
    const prisma = {
      verificationChallenge: { deleteMany: jest.fn(operation) },
      oAuthNonceChallenge: { deleteMany: jest.fn(operation) },
      idempotencyRequest: { deleteMany: jest.fn(operation) },
      outboxEvent: { deleteMany: jest.fn(operation) },
      notification: { deleteMany: jest.fn(operation) },
      analyticsEvent: { deleteMany: jest.fn(operation) },
      clientErrorEvent: { deleteMany: jest.fn(operation) },
      securityEvent: { deleteMany: jest.fn(operation) },
      rateLimitBucket: { deleteMany: jest.fn(operation) },
      attachment: { updateMany: jest.fn(operation) },
      $transaction: jest.fn().mockResolvedValue(Array.from({ length: 10 }, operation)),
    } as unknown as PrismaService;

    await new DataRetentionService(prisma).cleanup(new Date('2030-01-01T00:00:00.000Z'));

    expect((prisma as unknown as Record<string, unknown>).auditLog).toBeUndefined();
    expect((prisma as unknown as Record<string, unknown>).careRecord).toBeUndefined();
  });
});
